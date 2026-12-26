defmodule GigBeeswarm.Panel do
  @moduledoc false

  # The panel a layer's points are packed in: which way its axes run, where points lie in it for
  # packing, and how far each is drawn from its own place once packed.
  #
  # Where both axes are drawn as straight lines, points are packed where they are drawn, so they
  # touch on the page. Where the plot's coordinates bend either, as radial ones do both, they
  # are packed as in a flat panel of the same size, its axes running along its sides, and the
  # finished swarm is bent with everything else, as ggbeeswarm's is: its points then crowd together
  # or stand apart as the coordinates squeeze or stretch the panel.

  alias Giggly.DataFrame
  alias Giggly.Geom.Context

  @enforce_keys [:context, :across, :along, :sideways, :upward, :bent]
  defstruct @enforce_keys

  # `sideways` is the way the panel points are packed in runs as positions rise: along its width
  # (`:x`) or height, by 1 or -1; `upward`, the way it runs as values rise.
  @type t :: %__MODULE__{
          context: Context.t(),
          across: :x | :y,
          along: :x | :y,
          sideways: {:x | :y, 1 | -1},
          upward: {:x | :y, 1 | -1},
          bent: boolean()
        }

  # How far off an axis, in the panel's units, a straight one may seem by rounding.
  @straight 1.0e-9

  @doc false
  @spec new(Context.t(), :x | :y, :x | :y) :: t()
  def new(context, across, along) do
    sideways = direction(context, across, along)
    upward = direction(context, along, across)
    bent = :bent in [sideways, upward]

    %__MODULE__{
      context: context,
      across: across,
      along: along,
      sideways: if(bent, do: {across, 1}, else: sideways),
      upward: if(bent, do: {along, 1}, else: upward),
      bent: bent
    }
  end

  # Where each row lies in the panel it is packed in, 0 to 1 across its width and height.
  @doc false
  @spec places(t(), DataFrame.t()) :: [{term(), term()}]
  def places(%__MODULE__{bent: false} = panel, frame), do: drawn_places(panel.context, frame)

  def places(%__MODULE__{bent: true} = panel, frame) do
    extents = Context.extents(panel.context)

    Enum.zip(
      shares(DataFrame.pull(frame, :x), extents.x),
      shares(DataFrame.pull(frame, :y), extents.y)
    )
  end

  # How far right and up each point is drawn from its own place, in points, in a panel this size:
  # each given as its position across, its value, and its moves toward higher positions and higher
  # values, in points.
  @doc false
  @spec shifts(t(), [{number(), number(), {float(), float()}}], {float(), float()}) ::
          [{float(), float()}]
  def shifts(%__MODULE__{bent: false} = panel, moves, _size) do
    Enum.map(moves, fn {_middle, _value, {aside, climb}} ->
      case {panel.sideways, panel.upward} do
        {{:x, right}, {:y, up}} -> {right * aside, up * climb}
        {{:y, up}, {:x, right}} -> {right * climb, up * aside}
      end
    end)
  end

  def shifts(%__MODULE__{bent: true} = panel, moves, {width, height} = size) do
    aside_unit = unit(panel, panel.across, size)
    climb_unit = unit(panel, panel.along, size)
    middles = Enum.map(moves, fn {middle, _value, _move} -> middle end)
    values = Enum.map(moves, fn {_middle, value, _move} -> value end)

    moved_middles =
      Enum.map(moves, fn {middle, _value, {aside, _climb}} -> middle + aside * aside_unit end)

    moved_values =
      Enum.map(moves, fn {_middle, value, {_aside, climb}} -> value + climb * climb_unit end)

    Enum.zip_with(
      drawn_places(panel, middles, values),
      drawn_places(panel, moved_middles, moved_values),
      fn {from_x, from_y}, {to_x, to_y} ->
        {(to_x - from_x) * width, (to_y - from_y) * height}
      end
    )
  end

  # How much of an axis a point's length is, in a flat panel this size.
  defp unit(panel, axis, {width, height}) do
    extents = Context.extents(panel.context)
    span(Map.fetch!(extents, axis)) / if(axis == :x, do: width, else: height)
  end

  # The way the axis named first is drawn, or `:bent`: followed from end to end by its middle,
  # at both ends of the other axis and halfway, it is straight where every step goes one way.
  defp direction(context, across, along) do
    extents = Context.extents(context)
    [low, middle, high] = thirds(Map.fetch!(extents, across))

    extents
    |> Map.fetch!(along)
    |> thirds()
    |> Enum.flat_map(fn value ->
      context
      |> drawn_places(
        DataFrame.new([{across, [low, middle, high]}, {along, [value, value, value]}])
      )
      |> Enum.chunk_every(2, 1, :discard)
    end)
    |> Enum.map(fn [{from_x, from_y}, {to_x, to_y}] -> step(to_x - from_x, to_y - from_y) end)
    |> Enum.uniq()
    |> case do
      [{_side, _sign} = direction] -> direction
      _several -> :bent
    end
  end

  defp thirds({low, high}), do: [low, (low + high) / 2, high]

  defp step(right, up) when abs(up) < @straight and right > 0, do: {:x, 1}
  defp step(right, up) when abs(up) < @straight and right < 0, do: {:x, -1}
  defp step(right, up) when abs(right) < @straight and up > 0, do: {:y, 1}
  defp step(right, up) when abs(right) < @straight and up < 0, do: {:y, -1}
  defp step(_right, _up), do: :bent

  defp shares(positions, {low, _high} = extent) do
    span = span(extent)

    Enum.map(positions, fn position ->
      if is_number(position), do: (position - low) / span, else: position
    end)
  end

  # How far an axis reaches; one with no extent, a single value unwidened, is taken as 1 long.
  defp span({low, high}) when low == high, do: 1
  defp span({low, high}), do: high - low

  defp drawn_places(panel, across, values),
    do:
      drawn_places(panel.context, DataFrame.new([{panel.across, across}, {panel.along, values}]))

  defp drawn_places(context, frame) do
    placed = Context.transform(context, frame)
    Enum.zip(DataFrame.pull(placed, :x), DataFrame.pull(placed, :y))
  end
end
