require_relative "test_helper"
require "repo_rules"

class RepoRulesTest < Minitest::Test
  NOTE = "---\ntitle: Old\nfeed: show\n---\nBody\n".freeze

  def change(old_path, old_text = NOTE, status: "D")
    { status: status, old_path: old_path, old_text: old_text }
  end

  def redirects(changes, text)
    RepoRules.redirects(changes: changes, redirects_text: text)
  end

  # note_url

  def test_note_url_slugifies_filename
    assert_equal "/note/Concept-GEO-AIO-and-SEO",
                 RepoRules.note_url(path: "_notes/Public/Concept - GEO AIO and SEO.md", text: NOTE)
    assert_equal "/note/Project-PersonalBlog.js",
                 RepoRules.note_url(path: "_notes/Public/Project - PersonalBlog.js.md", text: NOTE)
  end

  # redirects

  def test_redirect_present_ok
    text = "# comment\n/note/Old-Note  /note/New-Note  301\n"
    assert_empty redirects([change("_notes/Public/Old Note.md")], text)
  end

  def test_redirect_with_html_suffix_ok
    assert_empty redirects([change("_notes/Public/Old Note.md")], "/note/Old-Note.html  /note/New  301\n")
  end

  def test_redirect_missing_fails
    findings = redirects([change("_notes/Public/Old Note.md", status: "R")], "/note/Other  /note/X  301\n")
    assert_equal 1, findings.size
    f = findings.first
    assert_equal "_redirects", f.path
    assert_equal 0, f.line
    assert_includes f.message, "_notes/Public/Old Note.md"
    assert_includes f.message, "/note/Old-Note"
  end

  def test_redirect_needs_301
    assert_equal 1, redirects([change("_notes/Public/Old Note.md")], "/note/Old-Note  /note/New  302\n").size
  end

  def test_redirect_uses_old_permalink
    old = "---\ntitle: Credits\npermalink: /credits\n---\nBody\n"
    assert_empty redirects([change("_notes/Public/Credits.md", old)], "/credits  /note/Thanks  301\n")
    findings = redirects([change("_notes/Public/Credits.md", old)], "/note/Credits  /note/Thanks  301\n")
    assert_includes findings.first.message, "/credits"
  end

  def test_commented_redirect_does_not_count
    assert_equal 1, redirects([change("_notes/Public/Old Note.md")], "# /note/Old-Note  /note/New  301\n").size
  end
end
