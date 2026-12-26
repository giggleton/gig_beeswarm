defmodule GigBeeswarm.Bands do
  @moduledoc false

  # The turns points take where each goes by its value's rank among those near it: a group's values
  # are cut into bands, those between one place its density is worked out at and the next
  # (`GigBeeswarm.Density.bands/3`), and a band's points are set evenly from side to side, in order
  # of value from the middle outward, each on the side the last was not. The highest outermost, each
  # band curves up at its ends, a smile; the lowest outermost, down, a frown.

  alias GigBeeswarm.Density

  # Each value's turn, from -1 to 1, in the values' order, equal ones in turn as they come; one
  # alone in its band is in the middle.
  @doc false
  @spec turns([number(), ...], number(), pos_integer(), :highest | :lowest) :: [float()]
  def turns(values, adjustment, count, outermost) do
    sorter = if outermost == :highest, do: :asc, else: :desc

    values
    |> Density.bands(adjustment, count)
    |> Enum.zip(values)
    |> Enum.with_index(fn {band, value}, index -> {band, value, index} end)
    |> Enum.group_by(fn {band, _value, _index} -> band end)
    |> Enum.flat_map(fn {_band, sharing} -> turned(sharing, sorter) end)
    |> Enum.sort()
    |> Enum.map(fn {_index, turn} -> turn end)
  end

  defp turned(sharing, sorter) do
    count = length(sharing)

    sharing
    |> Enum.sort_by(fn {_band, value, _index} -> value end, sorter)
    |> Enum.with_index(fn {_band, _value, index}, rank -> {index, turn(rank, count)} end)
  end

  defp turn(0, 1), do: 0.0
  defp turn(rank, count), do: place(rank, rem(count, 2)) / (count - 1)

  # Where a rank goes in half steps from the middle: an odd band's first in the middle, then right
  # and left in turn; an even one's left and right in turn, half a step out.
  defp place(rank, 1) when rem(rank, 2) == 1, do: rank + 1
  defp place(rank, 1), do: -rank
  defp place(rank, 0) when rem(rank, 2) == 1, do: rank
  defp place(rank, 0), do: -(rank + 1)
end
