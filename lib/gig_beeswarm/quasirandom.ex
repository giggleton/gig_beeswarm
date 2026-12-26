defmodule GigBeeswarm.Quasirandom do
  @moduledoc """
  Points spread sideways within the shape of their own distribution: wide where many of a group's
  values lie close together, narrow where few do, so a group's points outline its density as a
  violin does.

  It is the position `GigBeeswarm.geom_quasirandom/3` moves points by, and any layer drawing one
  mark a row may take it in `position:`, alone or with its options, so that a layer of labels moves
  as the points do:

      position: {GigBeeswarm.Quasirandom, width: 0.3}

  A group is the points at one position on the axis they are compared along or, with
  `dodge_width:`, those of one `group` there, unless every `group` in the layer is a single point,
  when the points at a position stay together. Each group's density is estimated with a normal
  kernel, and a point may move as far as `width:` where the density is greatest, and in proportion
  elsewhere. With the `:quasirandom` method the points take turns in order of value, each going
  where the van der Corput sequence sends it (the middle, halfway left, halfway right, then the
  gaps between), which spreads neighbours apart and draws the same plot every time. With
  `:pseudorandom` each goes to a random place, the same for the same `seed:`. A lone point stays in
  the middle, and a point with no value, or an infinite one, is left where it is.

  ## Options

  #{NimbleOptions.docs(GigBeeswarm.Quasirandom.Options.schema())}
  """

  # ggbeeswarm's `position_quasirandom()`. Its points' places are ggbeeswarm 0.7.3's to within
  # round-off. Departure: its `varwidth = TRUE` changes nothing, where its manual says it varies the
  # width by the groups' sizes; here it does what the manual says, by the square root of each
  # group's share of the largest, as vipor's `offsetX()`, which ggbeeswarm draws on, does.

  use Giggly.Position

  alias GigBeeswarm.Density
  alias GigBeeswarm.Quasirandom.Options
  alias Giggly.DataFrame

  @enforce_keys [:method, :width, :bandwidth, :bins, :varwidth, :dodge_width, :orientation, :seed]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          method: :quasirandom | :pseudorandom,
          width: :none | number(),
          bandwidth: number(),
          bins: pos_integer(),
          varwidth: boolean(),
          dodge_width: :none | number(),
          orientation: :none | :x | :y,
          seed: integer()
        }

  # The share of the space between two positions a group spreads over either side of its own.
  @width_share 0.4

  # Gaps smaller than the square root of a double's precision are rounding error, as ggplot2's
  # `resolution()` takes them.
  @tolerance :math.sqrt(2.220446049250313e-16)

  @impl Giggly.Position
  def options, do: Options.schema()

  @impl Giggly.Position
  def new(options) do
    absent = [width: :none, dodge_width: :none, orientation: :none]
    struct!(__MODULE__, Keyword.merge(absent, Keyword.take(options, @enforce_keys)))
  end

  @impl Giggly.Position
  def required_aesthetics(_position),
    do: [x: "it moves each point along one axis", y: "it moves each point along one axis"]

  @impl Giggly.Position
  def compute_layer(position, frame, axis_types) do
    {across, along} = axes(position.orientation, axis_types)

    moved =
      frame
      |> points(across, along)
      |> centred(dodge_width(position, frame))
      |> spread(position)

    places =
      frame
      |> DataFrame.pull(across)
      |> Enum.with_index(fn place, index -> Map.get(moved, index, double(place)) end)

    DataFrame.put(frame, across, places)
  end

  # Groups are set side by side only where one holds two points or more: where each holds one, as
  # where every point has a colour of its own, dodging would leave nothing to spread. A point with
  # no value counts, as ggbeeswarm counts it.
  defp dodge_width(position, frame) do
    groups = DataFrame.pull(frame, :group)
    if Enum.uniq(groups) == groups, do: :none, else: position.dodge_width
  end

  # The axis points move across and the one their values lie along: values up unless y is the one
  # discrete axis.
  defp axes(:x, _axis_types), do: {:x, :y}
  defp axes(:y, _axis_types), do: {:y, :x}
  defp axes(:none, %{x: x, y: :discrete}) when x != :discrete, do: {:y, :x}
  defp axes(:none, _axis_types), do: {:x, :y}

  # The rows with a place and a value, the only ones moved, each with where it stands in the table.
  defp points(frame, across, along) do
    [:panel, :group, across, along]
    |> Enum.map(fn name -> DataFrame.pull(frame, name) end)
    |> Enum.zip_with(fn [panel, group, place, value] ->
      %{panel: panel, group: group, place: place, value: value}
    end)
    |> Enum.with_index(fn point, index -> Map.put(point, :index, index) end)
    |> Enum.filter(fn point -> is_number(point.place) and is_number(point.value) end)
  end

  # Each point with the `centre` its group spreads round: its own place or, dodged, its group's
  # share of the width given, the groups at a place side by side in order.
  defp centred(points, :none),
    do: Enum.map(points, fn point -> Map.merge(point, %{centre: point.place, group: :all}) end)

  defp centred(points, width) do
    points
    |> Enum.group_by(fn point -> {point.panel, point.place} end)
    |> Enum.flat_map(fn {_place, sharing} -> dodged(sharing, width) end)
  end

  defp dodged(points, width) do
    groups =
      points
      |> Enum.map(fn point -> point.group end)
      |> Enum.uniq()
      |> Enum.sort()

    count = length(groups)

    centres =
      Map.new(Enum.with_index(groups), fn {group, index} ->
        {group, width * ((index + 0.5) / count - 0.5)}
      end)

    Enum.map(points, fn point ->
      Map.put(point, :centre, point.place + Map.fetch!(centres, point.group))
    end)
  end

  # Every point's place once spread, by where it stands in the table.
  defp spread([], _position), do: %{}

  defp spread(points, position) do
    widths = widths(points, position.width)
    turned = turned(points, position)

    groups =
      turned
      |> Enum.group_by(fn point -> {point.panel, point.place, point.group} end)
      |> Map.values()

    most =
      groups
      |> Enum.map(fn group -> length(group) end)
      |> Enum.max()

    groups
    |> Enum.flat_map(fn [%{panel: panel} | _rest] = group ->
      size = if position.varwidth, do: :math.sqrt(length(group) / most), else: 1.0
      placed(group, size * Map.fetch!(widths, panel), position)
    end)
    |> Map.new()
  end

  # How far a group in each panel may spread: the width given or, where none is, a share of the
  # smallest space between two centres in the panel, so that no two groups meet.
  defp widths(points, width) do
    points
    |> Enum.group_by(fn point -> point.panel end, fn point -> point.centre end)
    |> Map.new(fn {panel, centres} -> {panel, width(width, centres)} end)
  end

  defp width(:none, centres), do: @width_share * space(centres)
  defp width(width, _centres), do: width

  defp space(centres) do
    centres
    |> Enum.uniq()
    |> Enum.sort()
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [low, high] -> high - low end)
    |> Enum.filter(fn gap -> gap > @tolerance end)
    |> Enum.min(fn -> 1 end)
  end

  # Each point with its random `turn`, from -1 to 1, drawn in the table's order from its panel's own
  # stream, so that a panel's points depend on no other panel's.
  defp turned(points, %{method: :pseudorandom, seed: seed}) do
    {turned, _streams} =
      points
      |> Enum.sort_by(fn point -> point.index end)
      |> Enum.map_reduce(%{}, fn point, streams ->
        stream = Map.get_lazy(streams, point.panel, fn -> :rand.seed_s(:exsss, seed) end)
        {draw, stream} = :rand.uniform_s(stream)
        {Map.put(point, :turn, 2 * draw - 1), Map.put(streams, point.panel, stream)}
      end)

    turned
  end

  # Each point with the van der Corput sequence's `turn`, from -1 to 1, by its value's place among
  # its group's, equal values in the table's order.
  defp turned(points, %{method: :quasirandom}) do
    points
    |> Enum.group_by(fn point -> {point.panel, point.place, point.group} end)
    |> Enum.flat_map(fn {_group, sharing} ->
      sharing
      |> Enum.sort_by(fn point -> {point.value, point.index} end)
      |> Enum.with_index(fn point, index ->
        Map.put(point, :turn, 2 * van_der_corput(index + 1) - 1)
      end)
    end)
  end

  # The `count`th of the van der Corput sequence in base 2: its binary digits mirrored about the
  # point, so 1, 2, 3, 4 give a half, a quarter, three quarters, an eighth.
  defp van_der_corput(count), do: van_der_corput(count, 0.5)

  defp van_der_corput(0, _share), do: 0.0

  defp van_der_corput(count, share),
    do: rem(count, 2) * share + van_der_corput(div(count, 2), share / 2)

  defp placed([alone], _width, _position), do: [{alone.index, double(alone.centre)}]

  defp placed(group, width, position) do
    group
    |> Enum.map(fn point -> point.value end)
    |> Density.shares(position.bandwidth, position.bins)
    |> Enum.zip_with(group, fn share, point ->
      {point.index, point.centre + width * share * point.turn}
    end)
  end

  # A discrete axis's positions are integers until moved: every place comes out a double, so the
  # column stays one type.
  defp double(place) when is_number(place), do: place / 1
  defp double(missing), do: missing
end
