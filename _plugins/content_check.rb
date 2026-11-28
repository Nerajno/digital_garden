# Content checks (#47). Warns at build time, so script/check-build.sh (which
# greps the build log for "warn") fails on any broken note or data file.
# The rules live in script/lib/content_rules.rb and are unit-tested there:
#   - note front matter: YYYY-MM-DD dates, feed show/hide, quoted colon titles
#   - Liquid in a note outside {% raw %}, unless the note sets liquid: true
#   - [[wikilinks]] that match no note title, note filename or page title
#     (the same lookup _includes/Content.html uses)
#   - _data/*.yml parse; terms.yml entries have their required fields
require "set"
require_relative "../script/lib/content_rules"

Jekyll::Hooks.register :site, :post_read do |site|
  warn = ->(finding) { Jekyll.logger.warn "Warning:", "content check: #{finding}" }
  notes = site.collections["notes"]&.docs || []

  targets = Set.new
  notes.each { |d| targets << d.data["title"].to_s << d.data["slug"].to_s }
  site.pages.each { |p| targets << p.data["title"].to_s if p.data["title"] }

  notes.each do |doc|
    text = File.read(doc.path)
    path = doc.relative_path
    ContentRules.front_matter(path: path, text: text).each(&warn)
    ContentRules.liquid(path: path, text: text).each(&warn)
    ContentRules.wikilinks(path: path, text: text, targets: targets).each(&warn)
  end

  Dir[File.join(site.source, "_data", "*.yml")].sort.each do |file|
    ContentRules.data_file(path: "_data/#{File.basename(file)}", text: File.read(file)).each(&warn)
  end
end
