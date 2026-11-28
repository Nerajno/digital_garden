require_relative "test_helper"
require "tmpdir"
require "open3"

class RepoCheckCliTest < Minitest::Test
  SCRIPT = File.expand_path("../script/repo_check.rb", __dir__)
  NOTE = "---\ntitle: Old Note\nfeed: show\n---\nBody\n".freeze

  def setup
    @dir = Dir.mktmpdir
    git "init", "-q", "-b", "main"
    git "config", "user.email", "test@example.com"
    git "config", "user.name", "Test"
    write "_notes/Public/Old Note.md", NOTE
    write "_redirects", "# redirects\n"
    git "add", "."
    git "commit", "-q", "-m", "base"
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def git(*args)
    out, status = Open3.capture2e("git", *args, chdir: @dir)
    raise "git #{args.join(" ")} failed: #{out}" unless status.success?
    out
  end

  def write(path, text)
    full = File.join(@dir, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, text)
  end

  def run_check(base, env = {})
    Open3.capture2e({ "DENYLIST" => nil }.merge(env), "ruby", SCRIPT, base, chdir: @dir)
  end

  def test_cli_clean_repo_exits_0
    out, status = run_check("main")
    assert status.success?, out
    assert_match(/DENYLIST not set/, out)
  end

  def test_cli_deleted_note_without_redirect_exits_1
    git "checkout", "-q", "-b", "pr"
    git "rm", "-q", "_notes/Public/Old Note.md"
    git "commit", "-q", "-m", "delete"
    out, status = run_check("main")
    refute status.success?
    assert_match(%r{repo check: _redirects:0: _notes/Public/Old Note.md was renamed or deleted.*/note/Old-Note}, out)
  end

  def test_cli_renamed_note_with_redirect_exits_0
    git "checkout", "-q", "-b", "pr"
    git "mv", "_notes/Public/Old Note.md", "_notes/Public/New Note.md"
    write "_redirects", "/note/Old-Note  /note/New-Note  301\n"
    git "add", "."
    git "commit", "-q", "-m", "rename"
    out, status = run_check("main")
    assert status.success?, out
  end

  def test_cli_missing_base_ref_skips_redirects
    out, status = run_check("origin/nope")
    assert status.success?, out
    assert_match(%r{base origin/nope not found, skipping redirect check}, out)
  end

  def test_cli_private_file_and_denylist_fail
    write "_notes/200 Private/secret.md", "x\n"
    write "notes.md", "I worked at Acme.\n"
    git "add", "-f", "."
    git "commit", "-q", "-m", "oops"
    out, status = run_check("main", "DENYLIST" => " other , Acme ,")
    refute status.success?
    assert_match(%r{repo check: _notes/200 Private/secret.md:0: private note is committed}, out)
    assert_match(/repo check: notes.md:1: matches denylist entry #2/, out)
    refute_match(/acme/i, out)
  end

  def test_cli_move_keeping_url_exits_0
    git "checkout", "-q", "-b", "pr"
    FileUtils.mkdir_p(File.join(@dir, "_notes/Public/sub"))
    git "mv", "_notes/Public/Old Note.md", "_notes/Public/sub/Old Note.md"
    git "commit", "-q", "-m", "move"
    out, status = run_check("main")
    assert status.success?, out
  end

  def test_cli_base_equal_to_head_says_nothing_to_check
    out, status = run_check("main")
    assert status.success?, out
    assert_match(/no commits since main, nothing to check for redirects/, out)
  end
end
