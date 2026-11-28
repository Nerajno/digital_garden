# Content rules for notes and _data files (#47). Pure functions, stdlib only:
# each takes a repo-relative path and the file's text and returns Findings.
# _plugins/content_check.rb runs them at build time; test/content_rules_test.rb
# covers them.
require "yaml"
require "date"
require "set"

module ContentRules
  Finding = Struct.new(:path, :line, :message) do
    def to_s = "#{path}:#{line}: #{message}"
  end

  ISO_DATE = /\A["']?\d{4}-\d{2}-\d{2}["']?\z/
  FEEDS = %w[show hide].freeze
  RAW_SPAN = /\{%-?\s*raw\s*-?%\}.*?\{%-?\s*endraw\s*-?%\}/m
  LIQUID = /\{\{|\{%/
  WIKILINK = /\[\[([^\]]+)\]\]/
  TERM_FIELDS = %w[term topics stage added my_version definition].freeze

  # Splits a note into front matter and body, keeping 1-based file line numbers.
  Parts = Struct.new(:front_matter, :body, :body_start)

  module_function

  def split(text)
    lines = text.lines
    return nil unless lines.first&.chomp == "---"

    close = lines[1..].index { |l| l.chomp == "---" }
    return nil unless close

    Parts.new(lines[1..close].join, lines[(close + 2)..].to_a.join, close + 3)
  end

  def parse_yaml(text)
    YAML.safe_load(text, permitted_classes: [Date, Time], aliases: true)
  end

  def front_matter(path:, text:)
    parts = split(text)
    return [Finding.new(path, 1, "has no front matter. Start the file with a --- block")] unless parts

    findings = []
    parts.front_matter.each_line.with_index(2) do |line, n|
      key, value = line.chomp.match(/\A(\w+):\s*(.*)\z/)&.captures
      next unless key

      case key
      when "date", "tended"
        findings << Finding.new(path, n, "#{key} '#{value}' is not YYYY-MM-DD") unless value.match?(ISO_DATE)
      when "feed"
        findings << Finding.new(path, n, "feed '#{value}' must be show or hide") unless FEEDS.include?(value.delete("\"'"))
      when "title"
        if value.include?(": ") && !value.start_with?("\"", "'")
          findings << Finding.new(path, n, "title contains ': ', so quote it: title: \"#{value}\"")
        end
      end
    end

    begin
      parse_yaml(parts.front_matter)
    rescue Psych::SyntaxError => e
      line = e.line + 1
      findings << Finding.new(path, line, "front matter is not valid YAML (#{e.problem})") unless findings.any? { |f| f.line == line }
    end
    findings
  end

  def liquid(path:, text:)
    parts = split(text)
    return [] unless parts && !liquid_opt_in?(parts.front_matter)

    body = parts.body.gsub(RAW_SPAN) { |span| "\n" * span.count("\n") }
    body.each_line.with_index(parts.body_start).filter_map do |line, n|
      next unless line.match?(LIQUID)

      Finding.new(path, n, "Liquid in a note renders as code. Wrap it in {% raw %}…{% endraw %}, or set liquid: true if it is meant to run")
    end
  end

  def wikilinks(path:, text:, targets:)
    parts = split(text)
    return [] unless parts

    parts.body.each_line.with_index(parts.body_start).flat_map do |line, n|
      line.scan(WIKILINK).flatten.reject { |t| t.include?("::") || targets.include?(t) }.map do |t|
        Finding.new(path, n, "[[#{t}]] links to no published note. Fix the title or filename, or remove the brackets")
      end
    end
  end

  def data_file(path:, text:)
    data = begin
      parse_yaml(text)
    rescue Psych::SyntaxError => e
      return [Finding.new(path, e.line, "is not valid YAML (#{e.problem})")]
    end
    return [] unless File.basename(path) == "terms.yml" && data.is_a?(Array)

    term_lines = text.each_line.with_index(1).select { |l, _| l.start_with?("- ") }.map(&:last)
    data.each_with_index.filter_map do |entry, i|
      missing = TERM_FIELDS.select { |k| blank?(entry.is_a?(Hash) ? entry[k] : nil) }
      next if missing.empty?

      Finding.new(path, term_lines[i] || 0, "term '#{entry.is_a?(Hash) ? entry["term"] : "?"}' is missing #{missing.join(", ")}")
    end
  end

  def liquid_opt_in?(front_matter_text)
    data = parse_yaml(front_matter_text)
    data.is_a?(Hash) && data["liquid"] == true
  rescue Psych::SyntaxError
    false
  end

  def blank?(value)
    value.nil? || (value.respond_to?(:empty?) && value.empty?)
  end
end
