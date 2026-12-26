defmodule GigBeeswarm.Grid do
  @moduledoc false

  # Points set on a grid of cells as wide as a point, where `GigBeeswarm.Packing` keeps each at its
  # height: each goes to the middle of the row its height lies in, and a row's points fill its cells
  # side by side in the order given. `:square` keeps every row's cells in line, so a row of an even
  # number has one more on the higher side; `:center` sets each row evenly round the line; and `:hex`
  # sets its rows closer, each half a cell along from the next, so points lie between those of the
  # rows beside theirs.
  #
  # Heights are measured from where the grid starts, one height for every swarm of a layer, so
  # their rows line up. A height on the edge of two rows is in the lower.

  alias GigBeeswarm.Packing

  @type layout :: :square | :hex | :center

  # A share of a row, so that a height on a row's edge is not taken past it for its last digits.
  @tolerance 1.0e-9

  # Each point's move sideways and its move to its row's middle, in the order given, on a grid whose
  # cells are `cell` wide.
  @doc false
  @spec offsets([number()], layout(), Packing.side(), number()) :: [{float(), float()}]
  def offsets(heights, _layout, _side, cell) when cell == 0,
    do: Enum.map(heights, fn _height -> {0.0, 0.0} end)

  def offsets(heights, layout, side, cell) do
    step = step(layout, cell)
    rows = Enum.map(heights, fn height -> row(height / step) end)
    counts = Enum.frequencies(rows)

    {offsets, _filled} =
      heights
      |> Enum.zip(rows)
      |> Enum.map_reduce(%{}, fn {height, row}, filled ->
        nth = Map.get(filled, row, 0)
        first = first(layout, side, Map.fetch!(counts, row), Integer.mod(row, 2))
        {{(first + nth) * cell, (row + 0.5) * step - height}, Map.put(filled, row, nth + 1)}
      end)

    offsets
  end

  # How far apart the rows are: a cell, or as close as points between those of the next row can be.
  defp step(:hex, cell), do: cell * :math.sqrt(3) / 2
  defp step(_layout, cell), do: cell

  # The row a height lies in, the first of them starting at 0.
  defp row(share) when abs(share) < @tolerance, do: 0
  defp row(share), do: ceil(share - @tolerance) - 1

  # Where a row of this many starts, in cells from the line, in an even row (0) or an odd (1).
  defp first(:hex, :both, count, 0), do: -0.25 - div(count - 1, 2)
  defp first(:hex, :both, count, 1), do: 0.25 - div(count, 2)
  defp first(:hex, :after, _count, odd), do: odd / 2
  defp first(:hex, :before, count, odd), do: 1 - count - odd / 2
  defp first(_layout, :after, _count, _odd), do: 0
  defp first(_layout, :before, count, _odd), do: 1 - count
  defp first(:square, :both, count, _odd), do: -div(count - 1, 2)
  defp first(:center, :both, count, _odd), do: (1 - count) / 2
end
