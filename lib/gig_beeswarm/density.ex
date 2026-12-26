defmodule GigBeeswarm.Density do
  @moduledoc false

  # How densely values lie at each of them, as a share of the densest place: a Gaussian kernel
  # density estimate, worked out as R's `density()` documents and gives one, and read at the values
  # themselves. The places share out evenly the range from three bandwidths below the least value to
  # three above the greatest. Behind them is a grid of at least 512 points, a power of two past
  # that, reaching four bandwidths further each way: each value's weight is split between the two
  # grid points either side of it, the kernel is summed over those weights at every grid point, and
  # the places are read off the grid, and the values off the places, by linear interpolation. The
  # shares are R's to within round-off.

  @least_points 512
  @reach 4
  @cut 3

  # Each value's share, in the values' order, of the greatest density at any of `count` places, the
  # bandwidth `adjustment` times Silverman's. `values` is a list of two numbers or more, `count` 2 or
  # more.
  @doc false
  @spec shares([number(), ...], number(), pos_integer()) :: [float()]
  def shares([_first, _second | _rest] = values, adjustment, count) do
    bandwidth = adjustment * bandwidth(values)
    ends = ends(values, bandwidth)

    densities =
      values
      |> grid(bandwidth, ends, grid_points(count))
      |> read(places(ends, count))

    peak = Enum.max(densities)

    ends
    |> curve(densities)
    |> read(values)
    |> Enum.map(fn density -> density / peak end)
  end

  # Which two of the `count` places each value lies between, in the values' order: how many places
  # are below it, one on a place itself counted with those under it. The arguments are `shares/3`'s.
  @doc false
  @spec bands([number(), ...], number(), pos_integer()) :: [non_neg_integer()]
  def bands([_first, _second | _rest] = values, adjustment, count) do
    {from, _to} = ends = ends(values, adjustment * bandwidth(values))
    step = step(ends, count)
    Enum.map(values, fn value -> ceil((value - from) / step) end)
  end

  defp ends(values, bandwidth) do
    {least, greatest} = Enum.min_max(values)
    {least - @cut * bandwidth, greatest + @cut * bandwidth}
  end

  # Silverman's rule of thumb, R's `bw.nrd0()`: 0.9 of the lesser of the standard deviation and the
  # interquartile range over 1.34, less for more values. Where most values are one, the range is 0
  # and the deviation stands alone; where all are, their own size does, or 1 where they are 0.
  defp bandwidth(values) do
    0.9 * scale(values) * length(values) ** -0.2
  end

  defp scale([first | _rest] = values) do
    deviation = deviation(values)
    normal_range = interquartile_range(values) / 1.34

    cond do
      deviation == 0 and first == 0 -> 1.0
      deviation == 0 -> abs(first)
      normal_range == 0 -> deviation
      true -> min(deviation, normal_range)
    end
  end

  # The standard deviation, exactly 0 where every value is the same, which a rounded mean may miss.
  defp deviation(values) do
    case Enum.min_max(values) do
      {same, same} ->
        0.0

      _different ->
        count = length(values)
        mean = Enum.sum(values) / count

        squares =
          values
          |> Enum.map(fn value -> (value - mean) ** 2 end)
          |> Enum.sum()

        :math.sqrt(squares / (count - 1))
    end
  end

  # Between the quartiles, each read between its neighbours in order, R's type 7. `values` is a list
  # of two numbers or more.
  @doc false
  @spec interquartile_range([number(), ...]) :: number()
  def interquartile_range(values) do
    ordered =
      values
      |> Enum.sort()
      |> List.to_tuple()

    quartile(ordered, 0.75) - quartile(ordered, 0.25)
  end

  defp quartile(ordered, share) do
    place = (tuple_size(ordered) - 1) * share
    below = trunc(place)
    low = elem(ordered, below)
    low + (place - below) * (elem(ordered, below + 1) - low)
  end

  # How many points the grid takes for `count` places.
  defp grid_points(count) when count <= @least_points, do: @least_points

  defp grid_points(count) do
    exponent =
      count
      |> :math.log2()
      |> ceil()

    2 ** exponent
  end

  # The curve over the grid. The kernel's height is needed only at whole steps apart, and its scale
  # not at all, since every density is taken as a share of the greatest.
  defp grid(values, bandwidth, {from, to}, points) do
    ends = {from - @reach * bandwidth, to + @reach * bandwidth}
    step = step(ends, points)
    weights = weights(values, ends, step)

    kernel =
      0..(points - 1)
      |> Enum.map(fn apart -> :math.exp(-0.5 * (apart * step / bandwidth) ** 2) end)
      |> List.to_tuple()

    densities =
      Enum.map(0..(points - 1), fn point ->
        Enum.reduce(weights, 0.0, fn {knot, weight}, total ->
          total + weight * elem(kernel, abs(point - knot))
        end)
      end)

    curve(ends, densities)
  end

  # Each value split between the grid points either side of it, by how near it is to each.
  defp weights(values, {low, _high}, step) do
    values
    |> Enum.flat_map(fn value ->
      place = (value - low) / step
      below = trunc(place)
      [{below, 1 - (place - below)}, {below + 1, place - below}]
    end)
    |> Enum.group_by(
      fn {point, _weight} -> point end,
      fn {_point, weight} -> weight end
    )
    |> Enum.map(fn {point, weights} -> {point, Enum.sum(weights)} end)
  end

  defp places({from, _to} = ends, count) do
    step = step(ends, count)
    Enum.map(0..(count - 1), fn index -> from + index * step end)
  end

  defp step({from, to}, count), do: (to - from) / (count - 1)

  # Heights evenly spaced between two ends, read anywhere short of the last by linear interpolation.
  defp curve(ends, heights), do: {ends, List.to_tuple(heights)}

  defp read({{from, _to} = ends, heights}, places) do
    step = step(ends, tuple_size(heights))

    Enum.map(places, fn at ->
      place = (at - from) / step
      below = trunc(place)
      low = elem(heights, below)
      low + (place - below) * (elem(heights, below + 1) - low)
    end)
  end
end
