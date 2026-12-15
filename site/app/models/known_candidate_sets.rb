# The candidate sets the site knows by their packages (config/candidate_sets.yml),
# so a run on a set's exact sigmaos package maps to the set even when its
# image doesn't name it.
module KnownCandidateSets
  Entry = Data.define(:name, :source_commit, :created, :sigmaos)

  def self.all
    @all ||= YAML.safe_load_file(Rails.root.join("config", "candidate_sets.yml")).map do |name, set|
      Entry.new(name:, source_commit: set.fetch("source_commit"), created: set.fetch("created"), sigmaos: set.fetch("sigmaos"))
    end.freeze
  end

  def self.find(name) = all.find { |set| set.name == name }

  # The set built with exactly this sigmaos package version, or nil.
  def self.for_sigmaos(version) = version && all.find { |set| set.sigmaos == version }&.name
end
