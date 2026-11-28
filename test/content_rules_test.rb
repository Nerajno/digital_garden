require_relative "test_helper"
require "set"
require "content_rules"

class ContentRulesTest < Minitest::Test
  PATH = "_notes/Public/Example.md".freeze

  def note(front_matter, body = "Body text.\n")
    "---\n#{front_matter}---\n#{body}"
  end

  VALID_FM = <<~YAML.freeze
    title: Example
    feed: show
    date: 2026-11-28
    tended: "2026-11-28"
  YAML

  def fm(path: PATH, text:)
    ContentRules.front_matter(path: path, text: text)
  end

  def liquid(text)
    ContentRules.liquid(path: PATH, text: text)
  end

  def links(text, targets = Set["Example", "Other Note"])
    ContentRules.wikilinks(path: PATH, text: text, targets: targets)
  end

  # front matter

  def test_valid_note_has_no_findings
    text = note(VALID_FM, "See [[Other Note]].\n")
    assert_empty fm(text: text)
    assert_empty liquid(text)
    assert_empty links(text)
  end

  def test_date_not_iso_fails
    text = note("title: Example\ndate: 28/11/2026\nfeed: show\n")
    findings = fm(text: text)
    assert_equal 1, findings.size
    assert_equal 3, findings.first.line
    assert_match(/date/, findings.first.message)
    assert_equal "#{PATH}:3: #{findings.first.message}", findings.first.to_s
  end

  def test_feed_invalid_fails
    findings = fm(text: note("title: Example\nfeed: maybe\n"))
    assert_equal [3], findings.map(&:line)
    assert_match(/show or hide/, findings.first.message)
  end

  def test_unquoted_colon_title_fails
    findings = fm(text: note("title: Vue: Composables\nfeed: show\n"))
    assert_equal [2], findings.map(&:line)
    assert_match(/quote/i, findings.first.message)
  end

  def test_quoted_colon_title_ok
    assert_empty fm(text: note("title: \"Vue: Composables\"\nfeed: show\n"))
  end

  def test_unparseable_front_matter_fails
    findings = fm(text: note("title: Example\n  feed: [show\n"))
    assert_equal 1, findings.size
    assert_match(/front matter/i, findings.first.message)
  end

  def test_missing_front_matter_fails
    findings = fm(text: "No front matter here.\n")
    assert_equal [1], findings.map(&:line)
  end

  # Liquid

  def test_liquid_outside_raw_fails
    findings = liquid(note(VALID_FM, "Line one.\nPrinted {{ count }} here.\n"))
    assert_equal [8], findings.map(&:line)
    assert_match(/raw/, findings.first.message)
  end

  def test_liquid_tag_outside_raw_fails
    findings = liquid(note(VALID_FM, "{% include x.html %}\n"))
    assert_equal [7], findings.map(&:line)
  end

  def test_liquid_inside_raw_ok
    body = "```\n{% raw %}{{ count }}{% endraw %}\n```\nAnd `{% raw %}{{ x }}{% endraw %}` inline.\n"
    assert_empty liquid(note(VALID_FM, body))
  end

  def test_liquid_in_inline_code_fails
    findings = liquid(note(VALID_FM, "Printed `9` where `{{ count }}` should be.\n"))
    assert_equal [7], findings.map(&:line)
  end

  def test_liquid_opt_in_ok
    assert_empty liquid(note(VALID_FM + "liquid: true\n", "{% include x.html %}\n"))
  end

  # wikilinks

  def test_dead_wikilink_fails
    findings = links(note(VALID_FM, "Fine [[Other Note]].\nBroken [[Nope]].\n"))
    assert_equal [8], findings.map(&:line)
    assert_includes findings.first.message, "[[Nope]]"
  end

  def test_wikilink_resolves_by_slug
    assert_empty links(note(VALID_FM, "[[Work Notes Q1-26]]\n"), Set["Work Notes Q1-26"])
  end

  def test_external_wikilink_ignored
    assert_empty links(note(VALID_FM, "[[Docs::https://x.dev]]\n"))
  end

  # data files

  def test_terms_missing_field_fails
    text = <<~YAML
      - term: Composable
        topics: [Vue]
        stage: budding
        added: 2026-01-01
        my_version: Mine
        definition: Theirs
      - term: Ref
        topics: [Vue]
        stage: sprout
        added: 2026-01-01
        my_version: ""
    YAML
    findings = ContentRules.data_file(path: "_data/terms.yml", text: text)
    assert_equal [7], findings.map(&:line)
    assert_match(/my_version/, findings.first.message)
    assert_match(/definition/, findings.first.message)
  end

  def test_bad_yaml_data_fails
    findings = ContentRules.data_file(path: "_data/stages.yml", text: "- id: sprout\n\t label: x\n")
    assert_equal 1, findings.size
    assert_equal "_data/stages.yml", findings.first.path
  end

  def test_valid_data_ok
    assert_empty ContentRules.data_file(path: "_data/stages.yml", text: "- id: sprout\n  label: Sprout\n")
  end
end
