defmodule KinoImage.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/elixir-image/kino_image"

  def project do
    [
      app: :kino_image,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs(),
      source_url: @source_url,
      dialyzer: [
        plt_add_apps: [:mix, :ex_unit],
        flags: [:unmatched_returns, :error_handling, :underspecs]
      ]
    ]
  end

  def application do
    [
      mod: {KinoImage.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      # Until image 1.0 is on hex, the sibling checkout is used, and CI
      # clones it next to this one. Replace with {:image, "~> 1.0"} before
      # the first publish.
      {:image, path: "../image"},
      {:kino, "~> 0.19"},
      {:ex_doc, "~> 0.40", only: [:release, :dev], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ] ++ maybe_json_polyfill()
  end

  # json_polyfill (the EEP 68 :json module for OTP 26) is for this
  # project's own builds only: on OTP 26 the color dependency's
  # application requires it. OTP 26 consumers add it themselves (see
  # README), as for Image and Localize.
  defp maybe_json_polyfill do
    if Code.ensure_loaded?(:json) do
      []
    else
      [{:json_polyfill, "~> 0.2 or ~> 1.0", only: [:dev, :test]}]
    end
  end

  defp description do
    """
    Livebook smart cells for the Image library: compose an image
    transformation from a form, preview it and write the equivalent
    Elixir into the notebook.
    """
  end

  defp package do
    [
      maintainers: ["Kip Cole"],
      licenses: ["Apache-2.0"],
      links: links(),
      files: [
        "lib",
        "mix.exs",
        ".formatter.exs",
        "README*",
        "CHANGELOG*",
        "LICENSE*"
      ]
    ]
  end

  defp links do
    %{
      "GitHub" => @source_url,
      "Readme" => "#{@source_url}/blob/v#{@version}/README.md",
      "Changelog" => "#{@source_url}/blob/v#{@version}/CHANGELOG.md",
      "Image" => "https://github.com/elixir-image/image"
    }
  end

  defp docs do
    [
      source_ref: "v#{@version}",
      main: "readme",
      extras: [
        "README.md",
        "LICENSE.md",
        "CHANGELOG.md"
      ],
      formatters: ["html", "markdown"],
      groups_for_modules: [
        "Smart cells": [KinoImage.TransformCell],
        Internals: [KinoImage.Operations]
      ],
      skip_undefined_reference_warnings_on: ["CHANGELOG.md"]
    ]
  end
end
