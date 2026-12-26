defmodule GigBeeswarm do
  @moduledoc """
  Points for Giggly set side by side where they would lie on one another, so that every value in a
  group shows and the points together show the group's shape.

  `geom_quasirandom/3` adds a layer of such points to a `Giggly.Plot`, spread within the density of
  their group's values:

      iex> svg =
      ...>   %{"group" => ["a", "a", "a", "b", "b"], "value" => [1, 2, 2, 3, 4]}
      ...>   |> Giggly.Plot.new(%{x: :group, y: :value})
      ...>   |> GigBeeswarm.geom_quasirandom()
      ...>   |> Giggly.to_svg()
      ...>   |> IO.iodata_to_binary()
      iex> svg =~ "<circle"
      true

  The spreading is a position of its own, `GigBeeswarm.Quasirandom`, which any layer may take.
  """

  alias GigBeeswarm.Quasirandom
  alias Giggly.Plot

  @typedoc "A layer's mapping, as `Giggly.Plot`'s layer functions take one."
  @type mapping :: %{optional(atom()) => term()}

  @doc """
  Adds a layer of points spread sideways within the density of their group's values: a point at
  each row's `x` and `y`, as `Giggly.Plot.geom_point/3` draws it, moved across the axis the groups
  are set along, further where more of the group's values lie near its own.

  It needs `:x` and `:y`, and takes Giggly's options for points (`alpha:`, `colour:`, `fill:`,
  `shape:`, `size:`, `stroke:`) beside these:

  #{NimbleOptions.docs(Quasirandom.Options.schema())}

  Its position is `GigBeeswarm.Quasirandom`, which says how each point's place is worked out, so it
  takes no `position:`.

      iex> frame =
      ...>   %{"group" => ["a", "a", "a"], "value" => [5, 5, 5]}
      ...>   |> Giggly.Plot.new(%{x: :group, y: :value})
      ...>   |> GigBeeswarm.geom_quasirandom(width: 0.5)
      ...>   |> Giggly.layer_data()
      iex> Giggly.DataFrame.pull(frame, :x)
      [1.0, 0.75, 1.25]
  """
  @spec geom_quasirandom(Plot.t(), mapping() | keyword(), keyword()) :: Plot.t()
  def geom_quasirandom(plot, mapping_or_options \\ %{}, options \\ [])

  def geom_quasirandom(%Plot{} = plot, options, []) when is_list(options),
    do: geom_quasirandom(plot, %{}, options)

  def geom_quasirandom(%Plot{} = plot, mapping, options)
      when is_map(mapping) and is_list(options) do
    if Keyword.has_key?(options, :position) do
      raise ArgumentError,
            "GigBeeswarm.geom_quasirandom/3 takes no position:, since its points are placed by " <>
              "GigBeeswarm.Quasirandom; give that position to another layer to move it the same way"
    end

    {spreading, options} = Keyword.split(options, Keyword.keys(Quasirandom.Options.schema()))

    layer = [
      geom: Giggly.Geom.Point,
      position: {Quasirandom, spreading},
      function: "GigBeeswarm.geom_quasirandom/3"
    ]

    Plot.layer(plot, mapping, layer ++ options)
  end
end
