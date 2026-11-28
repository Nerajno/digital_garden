# Repository rules (#47): redirects for renamed or deleted notes, and the
# privacy guard. Pure functions, stdlib only. script/repo_check.rb feeds them
# from git; test/repo_rules_test.rb covers them.
require "digest"
require_relative "content_rules"

module RepoRules
  Finding = ContentRules::Finding

  # Same character set as Jekyll's "pretty" slugify, which builds /note/:title.
  SLUG_UNSAFE = /[^\p{M}\p{L}\p{Nd}._~!$&'()+,;=@]+/

  module_function

  # The URL a note was published at: its permalink, or /note/<pretty slug>.
  def note_url(path:, text:)
    parts = ContentRules.split(text)
    data = parts ? (ContentRules.parse_yaml(parts.front_matter) rescue nil) : nil
    permalink = data.is_a?(Hash) ? data["permalink"] : nil
    return permalink.to_s.sub(%r{/\z}, "") if permalink && !permalink.to_s.empty?

    "/note/" + File.basename(path, ".md").gsub(SLUG_UNSAFE, "-").gsub(/\A-|-\z/, "")
  end

  # changes: [{status: "D"|"R", old_path:, old_text:, new_path:, new_text:}]
  # (new_* only for renames). A rename that keeps its URL needs no redirect.
  def redirects(changes:, redirects_text:)
    sources = redirects_text.each_line.filter_map do |line|
      fields = line.split
      next if fields.empty? || fields.first.start_with?("#") || fields[2] != "301"

      fields.first.sub(/\.html\z/, "")
    end

    changes.filter_map do |c|
      url = note_url(path: c[:old_path], text: c[:old_text])
      next if sources.include?(url)
      next if c[:new_path] && note_url(path: c[:new_path], text: c[:new_text].to_s) == url

      Finding.new("_redirects", 0, "#{c[:old_path]} was renamed or deleted; add \"#{url}  <new url>  301\" to _redirects")
    end
  end

  PRIVATE_DIRS = ["_notes/000 Inbox/", "_notes/200 Private/"].freeze

  def private_paths(paths:)
    paths.select { |p| p.start_with?(*PRIVATE_DIRS) }.map do |p|
      Finding.new(p, 0, "private note is committed; remove it from git (git rm --cached)")
    end
  end

  # files: [{path:, text:}]. Findings name the entry number, never the term:
  # CI logs on a public repo are public. File names are scanned too, and a
  # path that contains a term is printed redacted (with a short hash of the
  # path, so a local `git ls-files` run can find it).
  def denylist(files:, terms:)
    patterns = terms.each_with_index.map do |term, i|
      words = term.split.map { |w| Regexp.escape(w) }.join("\\s+")
      [/(?<![\p{L}\p{N}])#{words}(?![\p{L}\p{N}])/i, i + 1]
    end
    return [] if patterns.empty?

    files.flat_map do |f|
      path_hits = patterns.select { |re, _| f[:path].match?(re) }
      shown = path_hits.empty? ? f[:path] : "<redacted path #{Digest::SHA256.hexdigest(f[:path])[0, 8]}>"
      name = path_hits.map { |_, i| Finding.new(shown, 0, "file name matches denylist entry ##{i}") }
      name + f[:text].each_line.with_index(1).flat_map do |line, n|
        patterns.select { |re, _| line.match?(re) }.map do |_, i|
          Finding.new(shown, n, "matches denylist entry ##{i}")
        end
      end
    end
  end
end
