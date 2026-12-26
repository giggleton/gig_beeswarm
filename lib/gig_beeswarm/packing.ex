defmodule GigBeeswarm.Packing do
  @moduledoc false

  # Circles set side by side along one line so that none overlaps another, each keeping its height.
  # They are placed one at a time, each at the least move sideways from the line that leaves it
  # overlapping none already placed, to the higher side where two moves are the least. `:swarm`
  # places them in the order given; `:compact_swarm` places next whichever can sit nearest the line,
  # the first of them in the order given.
  #
  # A placed circle bars a stretch of the line to one at another height: every place nearer than
  # half their two diameters together. The nearest free place either side is then the end of the last
  # of the barred stretches that run on from the line without a gap. Only circles within the widest
  # diameter in height can bar one another, so they are kept by height in bands that wide.

  @type circle :: {height :: number(), diameter :: number()}
  @type side :: :both | :before | :after

  # A share of the widest diameter, so that circles that touch are not taken to overlap for the last
  # digits of their places.
  @tolerance 1.0e-9

  # Each circle's move sideways, in the order given.
  @doc false
  @spec offsets([circle()], :swarm | :compact_swarm, side()) :: [float()]
  def offsets([], _layout, _side), do: []

  def offsets(circles, layout, side) do
    widest =
      circles
      |> Enum.map(fn {_height, diameter} -> diameter end)
      |> Enum.max()

    if widest == 0 do
      Enum.map(circles, fn _circle -> 0.0 end)
    else
      circles
      |> Enum.with_index(fn {height, diameter}, index ->
        %{index: index, height: height, diameter: diameter, band: floor(height / widest)}
      end)
      |> pack(layout, side, widest)
      |> Enum.sort()
      |> Enum.map(fn {_index, offset} -> offset end)
    end
  end

  defp pack(circles, :swarm, side, widest) do
    {placed, _bands} =
      Enum.map_reduce(circles, %{}, fn circle, bands ->
        offset = offset(circle, bands, side, widest)
        {{circle.index, offset}, put(bands, circle, offset)}
      end)

    placed
  end

  # Circles are placed ever further from the line, so every one placed is as near it as any still
  # waiting can sit. A stretch it bars to a waiting circle then runs outward over that circle's
  # nearest free place either side or stops short of it, never lies beyond, and the place is the
  # furthest end of any stretch so far. The queue holds each waiting circle by how far from the line
  # it would sit.
  defp pack(circles, :compact_swarm, side, widest) do
    waiting = Map.new(circles, fn circle -> {circle.index, {0.0, 0.0}} end)
    bands = Enum.group_by(circles, fn circle -> circle.band end)
    queue = :gb_sets.from_list(Enum.map(circles, fn circle -> {0.0, circle.index} end))
    by_index = Map.new(circles, fn circle -> {circle.index, circle} end)
    place_nearest(queue, waiting, %{side: side, widest: widest, bands: bands, circles: by_index})
  end

  defp place_nearest(_queue, waiting, _swarm) when map_size(waiting) == 0, do: []

  defp place_nearest(queue, waiting, swarm) do
    {{_distance, index}, queue} = :gb_sets.take_smallest(queue)
    {free, waiting} = Map.pop!(waiting, index)
    offset = nearest(free, swarm)

    placed =
      swarm.circles
      |> Map.fetch!(index)
      |> Map.put(:offset, offset)

    {queue, waiting} =
      placed
      |> near(swarm.bands)
      |> Enum.reduce({queue, waiting}, fn other, state -> push(state, other, placed, swarm) end)

    [{index, offset} | place_nearest(queue, waiting, swarm)]
  end

  # The queue and the waiting circles once `placed` has pushed `other` out as far as it bars it.
  defp push({queue, waiting}, other, placed, swarm) do
    with {:ok, {higher, lower} = free} <- Map.fetch(waiting, other.index),
         [{low, high}] <- barred(other, placed),
         pushed when pushed != free <- {max(higher, high), max(lower, -low)} do
      before = distance(nearest(free, swarm), swarm.widest)
      queue = :gb_sets.del_element({before, other.index}, queue)
      now = distance(nearest(pushed, swarm), swarm.widest)
      {:gb_sets.add_element({now, other.index}, queue), Map.put(waiting, other.index, pushed)}
    else
      _placed_or_clear_or_unmoved -> {queue, waiting}
    end
  end

  defp nearest({higher, _lower}, %{side: :after}), do: higher
  defp nearest({_higher, lower}, %{side: :before}), do: -lower

  defp nearest({higher, lower}, %{side: :both, widest: widest}),
    do: nearer(higher, lower, @tolerance * widest)

  # How far from the line, in widest diameters, rounded so that equal distances tie.
  defp distance(offset, widest), do: Float.round(abs(offset) / widest, 9)

  defp put(bands, circle, offset) do
    placed = Map.put(circle, :offset, offset)
    Map.update(bands, circle.band, [placed], fn others -> [placed | others] end)
  end

  defp near(circle, bands) do
    Enum.flat_map((circle.band - 1)..(circle.band + 1), fn band -> Map.get(bands, band, []) end)
  end

  defp offset(circle, bands, side, widest) do
    slack = @tolerance * widest

    barred =
      circle
      |> near(bands)
      |> Enum.flat_map(fn other -> barred(circle, other) end)

    case side do
      :after -> free(barred, slack)
      :before -> -free(mirrored(barred), slack)
      :both -> nearer(free(barred, slack), free(mirrored(barred), slack), slack)
    end
  end

  defp nearer(higher, lower, slack) when higher <= lower + slack, do: higher
  defp nearer(_higher, lower, _slack), do: -lower

  # The stretch another circle bars to this one, none where they pass above and below.
  defp barred(circle, other) do
    apart = (circle.diameter + other.diameter) / 2
    square = apart ** 2 - (circle.height - other.height) ** 2

    if square > 0 do
      reach = :math.sqrt(square)
      [{other.offset - reach, other.offset + reach}]
    else
      []
    end
  end

  defp mirrored(barred), do: Enum.map(barred, fn {low, high} -> {-high, -low} end)

  # The first free place from the line upward.
  defp free(barred, slack) do
    barred
    |> Enum.sort()
    |> Enum.reduce_while(0.0, fn {low, high}, place ->
      cond do
        low >= place - slack -> {:halt, place}
        high > place + slack -> {:cont, high}
        true -> {:cont, place}
      end
    end)
  end
end
