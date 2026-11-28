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

  # privacy

  def test_private_path_fails
    findings = RepoRules.private_paths(paths: ["_notes/200 Private/x.md", "_notes/000 Inbox/y.md"])
    assert_equal ["_notes/200 Private/x.md", "_notes/000 Inbox/y.md"], findings.map(&:path)
    assert_match(/git rm --cached/, findings.first.message)
  end

  def test_public_path_ok
    assert_empty RepoRules.private_paths(paths: ["_notes/Public/x.md", "README.md"])
  end

  def test_denylist_whole_word_case_insensitive
    files = [{ path: "a.md", text: "fine\nWorked at Acme Corp\nacmeish tool\n" }]
    findings = RepoRules.denylist(files: files, terms: ["acme"])
    assert_equal [["a.md", 2]], findings.map { |f| [f.path, f.line] }
  end

  def test_denylist_multi_word_term
    files = [{ path: "a.md", text: "client Big Bank here\n" }]
    assert_equal 1, RepoRules.denylist(files: files, terms: ["big bank"]).size
  end

  def test_privacy_message_hides_term
    files = [{ path: "a.md", text: "Acme\n" }]
    finding = RepoRules.denylist(files: files, terms: ["other", "Acme"]).first
    assert_includes finding.message, "#2"
    refute_match(/acme/i, finding.to_s)
  end

  def test_empty_denylist_no_findings
    assert_empty RepoRules.denylist(files: [{ path: "a.md", text: "Acme\n" }], terms: [])
  end

  def test_denylist_redacts_path_containing_term
    files = [{ path: "_notes/Public/Acme Project.md", text: "Acme shipped\n" }]
    findings = RepoRules.denylist(files: files, terms: ["acme"])
    refute_empty findings
    findings.each { |f| refute_match(/acme/i, f.to_s) }
  end

  def test_denylist_flags_term_in_filename_only
    files = [{ path: "_notes/Public/Acme.md", text: "nothing here\n" }]
    findings = RepoRules.denylist(files: files, terms: ["acme"])
    assert_equal 1, findings.size
    assert_equal 0, findings.first.line
    assert_includes findings.first.message, "#1"
    refute_match(/acme/i, findings.first.to_s)
  end

  def test_rename_keeping_url_needs_no_redirect
    old = "---\ntitle: Credits\npermalink: /credits\n---\nBody\n"
    moved = { status: "R", old_path: "_notes/Public/Credits.md", old_text: old,
              new_path: "_notes/Public/Credits Page.md", new_text: old }
    assert_empty redirects([moved], "")
    sub = { status: "R", old_path: "_notes/Public/Old Note.md", old_text: NOTE,
            new_path: "_notes/Public/sub/Old Note.md", new_text: NOTE }
    assert_empty redirects([sub], "")
  end
end
