# Two-track stage rules (#66). Warns at build time, so the build check
# (script/check-build.sh greps for "warn") fails on any broken note.
# Only published notes (feed: show) are checked. A note's track comes from
# its `type:` in _data/note_types.yml; stages and their tracks live in
# _data/stages.yml.
#
#   1. stage is a written stage from stages.yml, or absent
#   2. a flower-track note never has stage: fruit
#   3. a food-track note never has stage: bloom
#   4. stage: composted needs a non-empty composted_reason
#   5. composted_reason on a note that isn't composted
#   6. dormant is computed from `tended`, never written
#   7. origin is an id in _data/origins.yml, or absent (absent = seed)
Jekyll::Hooks.register :site, :post_read do |site|
  stages  = site.data["stages"] || []
  written = stages.select { |s| s["written"] }.map { |s| s["id"] }
  tracks  = (site.data["note_types"] || []).to_h { |t| [t["id"], t["track"]] }
  allowed = written.join(", ")
  warn = ->(doc, msg) { Jekyll.logger.warn "Warning:", "stage check: #{doc.relative_path} #{msg}" }

  site.collections["notes"]&.docs&.each do |doc|
    next unless doc.data["feed"] == "show"
    stage  = doc.data["stage"]
    reason = doc.data["composted_reason"].to_s.strip
    track  = tracks[doc.data["type"]]

    origins = (site.data["origins"] || []).map { |o| o["id"] }
    if doc.data.key?("origin") && !origins.include?(doc.data["origin"])
      warn.(doc, "has unknown origin '#{doc.data["origin"]}'. Allowed: #{origins.join(", ")} (or no origin, which means seed)")
    end

    if stage == "dormant"
      warn.(doc, "has stage 'dormant', which is computed from `tended` and never written. Use one of: #{allowed}")
    elsif !stage.nil? && !written.include?(stage)
      warn.(doc, "has unknown stage '#{stage}'. Allowed: #{allowed} (or no stage)")
    end

    if stage == "fruit" && track == "flower"
      warn.(doc, "is type '#{doc.data["type"]}' (flower track) but has stage 'fruit'. Flower-track notes reach 'bloom'")
    end

    if stage == "bloom" && track == "food"
      warn.(doc, "is type '#{doc.data["type"]}' (food track) but has stage 'bloom'. Food-track notes reach 'fruit'")
    end

    if stage == "composted" && reason.empty?
      warn.(doc, "has stage 'composted' but no composted_reason. Add one line on why it was retired and what it taught")
    end

    if stage != "composted" && !reason.empty?
      warn.(doc, "has a composted_reason but stage '#{stage || "none"}'. Set stage: composted or remove composted_reason")
    end
  end
end
