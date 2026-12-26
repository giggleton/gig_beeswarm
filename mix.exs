defmodule GigBeeswarm.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/giggleton/gig_beeswarm"

  def project do
    [
      app: :gig_beeswarm,
      version: @version,
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      aliases: aliases(),
      description:
        "Points for Giggly spread side by side by how many share a value, so a group's shape shows.",
      source_url: @source_url,
      package: [licenses: ["MIT"], links: %{"GitHub" => @source_url}],
      docs: [main: "GigBeeswarm", source_ref: "v#{@version}", extras: ["CHANGELOG.md"]]
    ]
  end

  # `mix quality` runs in test, the environment its `mix test` step needs.
  def cli do
    [preferred_envs: [quality: :test]]
  end

  def application do
    [extra_applications: [:logger]]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  # Giggly holds the plugin API this package builds on (`Giggly.Position`), first released in 0.5.0.
  # NimbleOptions writes the options' documentation.
  defp deps do
    [
      {:giggly, "~> 0.5.0"},
      {:nimble_options, "~> 1.1"},
      {:gig_datasets, "~> 0.2.0", only: [:dev, :test]},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40", only: :dev, runtime: false},
      # Pinned exactly: the mutation-testing skill's runner builds mutants through muex's library
      # internals, checked against this version, so an upgrade re-checks the runner.
      {:muex, "== 0.11.3", only: [:dev, :test], runtime: false}
    ]
  end

  # The commit gate: run bare before every commit; it stops at the first step that fails.
  defp aliases do
    [
      quality: [
        "format --check-formatted",
        "hex.audit",
        "compile --warnings-as-errors",
        "test --warnings-as-errors",
        "credo --strict"
      ]
    ]
  end
end
