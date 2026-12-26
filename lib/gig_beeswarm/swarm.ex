defmodule GigBeeswarm.Swarm do
  @moduledoc false

  # A panel's points set side by side, a drawing (`Giggly.Drawing`): worked out once the panel's
  # size is known. Each point is what Giggly drew for its row, its place in the panel's units and
  # its size in points. The points at one position are a swarm: they are put in the order they are
  # placed in, packed (`GigBeeswarm.Packing`) at their heights in points, or set on a grid
  # (`GigBeeswarm.Grid`), and those outside the corral dealt with; then each is drawn moved, in the
  # table's order.

  alias GigBeeswarm.{Density, Grid, Packing, Panel}
  alias Giggly.Drawing.Translation

  @enforce_keys [:points, :panel, :settings]
  defstruct @enforce_keys

  # A point: its position across and its value, as the axes hold them; its place in the panel it is
  # packed in, and those of its corral's two ends, level with it, in the panel's units
  # (`Panel.places/2`), and those its layer's lowest and highest values would have there; its size
  # in points; and what it is drawn with.
  @type point :: %{
          middle: number() | atom() | nil,
          value: number() | atom() | nil,
          place: {float(), float()},
          edges: {{float(), float()}, {float(), float()}},
          ends: {{float(), float()}, {float(), float()}},
          diameter: float(),
          primitives: list()
        }

  @type t :: %__MODULE__{
          points: [point()],
          panel: Panel.t(),
          settings: %{
            method: :swarm | :compact_swarm | Grid.layout(),
            spacing: number(),
            side: Packing.side(),
            priority: :ascending | :descending | :density | :random | :none,
            corral: :none | :gutter | :wrap | :random | :omit,
            preserve_data_axis: boolean(),
            seed: integer()
          }
        }

  # How many places the density that orders points is worked out at, R's own default.
  @density_places 512

  defimpl Giggly.Drawing do
    alias GigBeeswarm.Swarm

    def draw(swarm, size), do: Swarm.drawn(swarm, size)
  end

  # The points moved, in a panel this many points wide and high.
  @doc false
  @spec drawn(t(), {float(), float()}) :: [Translation.t()]
  def drawn(swarm, size) do
    points = Enum.with_index(swarm.points)

    {still, moving} =
      Enum.split_with(points, fn {point, _index} ->
        not (is_number(point.middle) and is_number(point.value))
      end)

    cell = cell(moving, swarm.settings.spacing)

    {moved, _stream} =
      moving
      |> Enum.group_by(fn {point, _index} -> point.middle end)
      |> Enum.sort()
      |> Enum.flat_map_reduce(
        :rand.seed_s(:exsss, swarm.settings.seed),
        fn {_middle, sharing}, stream ->
          {laid, stream} = laid(sharing, swarm, cell, size, stream)
          kept(laid, swarm, size, stream)
        end
      )

    shifted =
      moved
      |> Enum.map(fn {_index, point, move} -> {point.middle, point.value, move} end)
      |> then(fn moves -> Panel.shifts(swarm.panel, moves, size) end)
      |> Enum.zip_with(moved, fn shift, {index, point, _move} -> {index, point, shift} end)

    still
    |> Enum.map(fn {point, index} -> {index, point, {0.0, 0.0}} end)
    |> Enum.concat(shifted)
    |> Enum.sort_by(fn {index, _point, _shift} -> index end)
    |> Enum.map(fn {_index, point, shift} ->
      %Translation{offset: shift, primitives: point.primitives}
    end)
  end

  # One swarm's points, each with its moves toward higher positions and higher values, in points.
  # A grid's are laid out in the table's order, whatever their priority.
  defp laid(sharing, %{settings: %{method: method} = settings, panel: panel}, cell, size, stream)
       when method in [:square, :hex, :center] do
    moves =
      sharing
      |> Enum.map(fn {point, _index} ->
        height(point.place, panel, size) - grid_start(point, panel, size)
      end)
      |> Grid.offsets(method, settings.side, cell)

    laid =
      Enum.zip_with(sharing, moves, fn point, {aside, climb} ->
        {point, {aside, if(settings.preserve_data_axis, do: 0.0, else: climb)}}
      end)

    {laid, stream}
  end

  defp laid(sharing, %{settings: settings, panel: panel}, _cell, size, stream) do
    {ordered, stream} = ordered(sharing, settings.priority, stream)

    laid =
      ordered
      |> Enum.map(fn {point, _index} ->
        {height(point.place, panel, size), settings.spacing * point.diameter}
      end)
      |> Packing.offsets(settings.method, settings.side)
      |> Enum.zip_with(ordered, fn aside, point -> {point, {aside, 0.0}} end)

    {laid, stream}
  end

  # The points that are drawn once their corral is kept to.
  defp kept(laid, swarm, size, stream) do
    Enum.flat_map_reduce(laid, stream, fn {{point, index}, {aside, climb}}, stream ->
      {kept, stream} =
        corralled(aside, edges(point, swarm.panel.sideways, size), swarm.settings.corral, stream)

      {Enum.map(kept, fn aside -> {index, point, {aside, climb}} end), stream}
    end)
  end

  # How wide a grid's cells are, in points: as the widest point drawn, spaced.
  defp cell(moving, spacing) do
    moving
    |> Enum.map(fn {point, _index} -> spacing * point.diameter end)
    |> Enum.max(fn -> 0.0 end)
  end

  # Where the grid's first row starts, a hundredth of the layer's values below the lowest, as
  # ggbeeswarm starts it.
  defp grid_start(%{ends: {lowest, highest}}, panel, size) do
    low = height(lowest, panel, size)
    low - 0.01 * (height(highest, panel, size) - low)
  end

  # How far a place lies the way values rise, in points.
  defp height({_across, up}, %{upward: {:y, sign}}, {_width, height}), do: sign * up * height
  defp height({across, _up}, %{upward: {:x, sign}}, {width, _height}), do: sign * across * width

  # How far its corral's lower and higher ends are from a point's place, in points.
  defp edges(%{place: {across, _up}, edges: {{low, _}, {high, _}}}, {:x, sign}, {width, _height}),
    do: {sign * (low - across) * width, sign * (high - across) * width}

  defp edges(%{place: {_across, up}, edges: {{_, low}, {_, high}}}, {:y, sign}, {_width, height}),
    do: {sign * (low - up) * height, sign * (high - up) * height}

  # The points in the order they are placed, equal ones in the table's.
  defp ordered(points, :none, stream), do: {points, stream}

  defp ordered(points, :ascending, stream),
    do: {Enum.sort_by(points, fn {point, _index} -> point.value end), stream}

  defp ordered(points, :descending, stream),
    do: {Enum.sort_by(points, fn {point, _index} -> point.value end, :desc), stream}

  defp ordered([alone], :density, stream), do: {[alone], stream}

  defp ordered(points, :density, stream) do
    ordered =
      points
      |> Enum.map(fn {point, _index} -> point.value end)
      |> Density.shares(1, @density_places)
      |> Enum.zip(points)
      |> Enum.sort_by(fn {share, _point} -> share end, :desc)
      |> Enum.map(fn {_share, point} -> point end)

    {ordered, stream}
  end

  defp ordered(points, :random, stream) do
    {drawn, stream} =
      Enum.map_reduce(points, stream, fn point, stream ->
        {draw, stream} = :rand.uniform_s(stream)
        {{draw, point}, stream}
      end)

    ordered =
      drawn
      |> Enum.sort_by(fn {draw, _point} -> draw end)
      |> Enum.map(fn {_draw, point} -> point end)

    {ordered, stream}
  end

  # A point's move once its corral is kept to: a list of one, or of none where it is left out.
  defp corralled(offset, _edges, :none, stream), do: {[offset], stream}

  defp corralled(offset, {low, high}, _corral, stream) when offset >= low and offset <= high,
    do: {[offset], stream}

  defp corralled(_offset, _edges, :omit, stream), do: {[], stream}

  defp corralled(offset, {low, high}, :gutter, stream),
    do: {[offset |> max(low) |> min(high)], stream}

  defp corralled(offset, {low, high}, :wrap, stream),
    do:
      {[low + :math.fmod(:math.fmod(offset - low, high - low) + high - low, high - low)], stream}

  defp corralled(_offset, {low, high}, :random, stream) do
    {draw, stream} = :rand.uniform_s(stream)
    {[low + draw * (high - low)], stream}
  end
end
