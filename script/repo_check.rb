#!/usr/bin/env ruby
# Repository checks (#47), run by script/check-build.sh:
#   ruby script/repo_check.rb [BASE_REF]   (default origin/main)
# - a note in _notes/Public renamed or deleted since BASE_REF needs a 301
# - nothing under _notes/000 Inbox/ or _notes/200 Private/ is committed
# - no tracked text file matches a name in $DENYLIST (comma-separated)
# Exits 1 if anything fails. Stdlib only, so it runs without bundler.
require "open3"
require_relative "lib/repo_rules"

def git(*args)
  out, status = Open3.capture2("git", *args)
  [out, status.success?]
end

def note(msg) = puts("repo check: #{msg}")

base = ARGV[0] || "origin/main"
findings = []
tracked = git("ls-files", "-z").first.split("\0")

findings.concat(RepoRules.private_paths(paths: tracked))

terms = ENV.fetch("DENYLIST", "").split(",").map(&:strip).reject(&:empty?)
if terms.empty?
  note "DENYLIST not set, skipping name scan"
else
  files = tracked.filter_map do |path|
    next if path.start_with?("vendor/") || path == "Gemfile.lock" || !File.file?(path)

    text = File.binread(path)
    next if text.byteslice(0, 8192).include?("\0")

    { path: path, text: text.force_encoding("UTF-8").scrub }
  end
  findings.concat(RepoRules.denylist(files: files, terms: terms))
end

if git("rev-parse", "--verify", "--quiet", "#{base}^{commit}").last
  merge_base = git("merge-base", base, "HEAD").first.strip
  note "no commits since #{base}, nothing to check for redirects" if merge_base == git("rev-parse", "HEAD").first.strip
  diff = git("diff", "--name-status", "-M", "-z", "--diff-filter=DR", "#{merge_base}..HEAD", "--", "_notes/Public").first
  fields = diff.split("\0")
  changes = []
  until fields.empty?
    status = fields.shift
    change = { status: status[0], old_path: fields.shift }
    change[:old_text] = git("show", "#{merge_base}:#{change[:old_path]}").first
    if status.start_with?("R")
      change[:new_path] = fields.shift
      change[:new_text] = git("show", "HEAD:#{change[:new_path]}").first
    end
    changes << change
  end
  redirects_text = File.exist?("_redirects") ? File.read("_redirects") : ""
  findings.concat(RepoRules.redirects(changes: changes, redirects_text: redirects_text))
else
  note "base #{base} not found, skipping redirect check"
end

findings.each { |f| note f }
exit(findings.empty? ? 0 : 1)
