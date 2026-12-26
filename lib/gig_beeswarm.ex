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

  `geom_beeswarm/3` adds a layer of points packed side by side instead, touching but not overlapping,
  each at its own value or, where asked for, in rows on a grid.

  The spreading is a position of its own, `GigBeeswarm.Quasirandom`, which any layer may take. The
  packing goes by the points' size on the page, so no other layer can be moved with it.
  """

  alias GigBeeswarm.{Beeswarm, Quasirandom}
  alias Giggly.Plot

  @typedoc "A layer's mapping, as `Giggly.Plot`'s layer functions take one."
  @type mapping :: %{optional(atom()) => term()}

  @doc """
  Adds a layer of points set side by side: a point at each row's `x` and `y`, as
  `Giggly.Plot.geom_point/3` draws it, moved across the axis the groups are set along by just
  enough that no two at one position overlap.

  It needs `:x` and `:y`, and takes Giggly's options for points (`alpha:`, `colour:`, `fill:`,
  `shape:`, `size:`, `stroke:`) beside these:

  #{NimbleOptions.docs(Beeswarm.options())}

  With `method:` `:square`, `:hex` or `:center` the points are set in rows as high as a point, so each
  is drawn at the middle of its row and not at its own value, up to half a point's size off, unless
  `preserve_data_axis: true` keeps it there. The rows line up between groups and panels, and where
  points differ in size they are all as high as the largest.

  The points are placed as the plot is drawn, by their size on the page, so they touch without
  overlapping whatever size the plot is drawn at, and points of several sizes each take the room
  they need. A point takes the room of a circle of its size, whatever its `shape:`, so the corners of
  squares and triangles may meet.

  A swarm is as wide as its points need: a crowded one runs into its neighbours, and past the
  panel's edge, where its points are cut off, since the axes are set before the points are placed.
  Smaller points (`size:`), a larger plot, `method: :compact_swarm` or `corral:` keep it in, and
  `geom_quasirandom/3` never needs more room than its `width:`.

  The points at one position make one swarm, whatever their group; `position: {:dodge, width: 0.8}`
  sets each group's beside the others. A point with no value is not drawn.

  Where the plot's coordinates bend its axes, as `Giggly.Plot.coord_radial/2` does, the points are
  set side by side as in a flat panel of the same size and the finished swarm is bent with the
  axes, so they no longer just touch: they crowd together where the panel is squeezed, toward a
  circle's middle, and stand apart where it is stretched. `spacing:` sets them wider or closer.

      iex> svg =
      ...>   %{"group" => ["a", "a", "a"], "value" => [5, 5, 5]}
      ...>   |> Giggly.Plot.new(%{x: :group, y: :value})
      ...>   |> GigBeeswarm.geom_beeswarm(size: 3, corral: :gutter)
      ...>   |> Giggly.to_svg()
      ...>   |> IO.iodata_to_binary()
      iex> svg =~ "<circle"
      true
  """
  @spec geom_beeswarm(Plot.t(), mapping() | keyword(), keyword()) :: Plot.t()
  def geom_beeswarm(plot, mapping_or_options \\ %{}, options \\ [])

  def geom_beeswarm(%Plot{} = plot, options, []) when is_list(options),
    do: geom_beeswarm(plot, %{}, options)

  def geom_beeswarm(%Plot{} = plot, mapping, options) when is_map(mapping) and is_list(options),
    do:
      Plot.layer(
        plot,
        mapping,
        [geom: Beeswarm, function: "GigBeeswarm.geom_beeswarm/3"] ++ options
      )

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
      geom: :point,
      position: {Quasirandom, spreading},
      function: "GigBeeswarm.geom_quasirandom/3"
    ]

    Plot.layer(plot, mapping, layer ++ options)
  end
end
