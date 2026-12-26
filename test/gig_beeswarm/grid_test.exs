defmodule GigBeeswarm.GridTest do
  use ExUnit.Case, async: true

  alias GigBeeswarm.Grid

  # Golden: ggbeeswarm 0.7.3's own places for these values at `cex = 5`, printed by `layer_data()` in
  # the image `giggly-r:ggplot2-4.0.3-ggbeeswarm`: the moves sideways in cells, and the values moved
  # to. Its cells are half a value high and its grid starts at -0.1, a hundredth of the values below
  # the lowest.
  @values [4.41, 5.03, 3.48, 3.64, 6.18, 4.07, 6.32, 5.62, 4.95, 4, 4.17, 4.65, 5, 3, 3, 4, 0, 10]

  @square_rows [
    4.65,
    5.15,
    3.65,
    3.65,
    6.15,
    4.15,
    6.15,
    5.65,
    5.15,
    4.15,
    4.15,
    4.65,
    5.15,
    3.15,
    3.15,
    4.15,
    0.15,
    10.15
  ]

  @hex_rows [
    4.44663,
    4.87965,
    3.58061,
    3.58061,
    6.17868,
    4.01362,
    6.17868,
    5.74567,
    4.87965,
    4.01362,
    4.01362,
    4.44663,
    4.87965,
    3.1476,
    3.1476,
    4.01362,
    0.116506,
    10.0758
  ]

  @asides %{
    {:square, :both} => [0, -1, 0, 1, 0, -1, 1, 0, 0, 0, 1, 1, 1, 0, 1, 2, 0, 0],
    {:square, :after} => [0, 0, 0, 1, 0, 0, 1, 0, 1, 1, 2, 1, 2, 0, 1, 3, 0, 0],
    {:square, :before} => [-1, -2, -1, 0, -1, -3, 0, 0, -1, -2, -1, 0, 0, -1, 0, 0, 0, 0],
    {:hex, :both} => [
      -0.25,
      -0.75,
      -0.25,
      0.75,
      -0.25,
      -1.75,
      0.75,
      0.25,
      0.25,
      -0.75,
      0.25,
      0.75,
      1.25,
      -0.75,
      0.25,
      1.25,
      -0.25,
      0.25
    ],
    {:hex, :after} => [0, 0.5, 0, 1, 0, 0.5, 1, 0.5, 1.5, 1.5, 2.5, 1, 2.5, 0.5, 1.5, 3.5, 0, 0.5],
    {:hex, :before} => [
      -1,
      -2.5,
      -1,
      0,
      -1,
      -3.5,
      0,
      -0.5,
      -1.5,
      -2.5,
      -1.5,
      0,
      -0.5,
      -1.5,
      -0.5,
      -0.5,
      0,
      -0.5
    ],
    {:center, :both} => [
      -0.5,
      -1,
      -0.5,
      0.5,
      -0.5,
      -1.5,
      0.5,
      0,
      0,
      -0.5,
      0.5,
      0.5,
      1,
      -0.5,
      0.5,
      1.5,
      0,
      0
    ],
    {:center, :after} => [0, 0, 0, 1, 0, 0, 1, 0, 1, 1, 2, 1, 2, 0, 1, 3, 0, 0],
    {:center, :before} => [-1, -2, -1, 0, -1, -3, 0, 0, -1, -2, -1, 0, 0, -1, 0, 0, 0, 0]
  }

  defp offsets(values, layout, side) do
    values
    |> Enum.map(fn value -> value + 0.1 end)
    |> Grid.offsets(layout, side, 0.5)
  end

  defp assert_near(actual, expected, tolerance) do
    assert length(actual) == length(expected)

    actual
    |> Enum.zip(expected)
    |> Enum.each(fn {actual, expected} -> assert_in_delta actual, expected, tolerance end)
  end

  for layout <- [:square, :hex, :center], side <- [:both, :after, :before] do
    test "#{layout} fills its rows as R does, its points going #{side}" do
      moves = offsets(@values, unquote(layout), unquote(side))
      asides = Enum.map(moves, fn {aside, _climb} -> aside / 0.5 end)
      assert_near(asides, Map.fetch!(@asides, {unquote(layout), unquote(side)}), 1.0e-9)

      placed = Enum.zip_with(@values, moves, fn value, {_aside, climb} -> value + climb end)
      rows = if unquote(layout) == :hex, do: @hex_rows, else: @square_rows
      assert_near(placed, rows, 1.0e-4)
    end
  end

  # Golden: printed as those above, for five equal values and one far off.
  test "hex sets an odd number in an even row a quarter of a cell to the lower side" do
    asides =
      [0, 0, 0, 0, 0] |> offsets(:hex, :both) |> Enum.map(fn {aside, _climb} -> aside / 0.5 end)

    assert_near(asides, [-2.25, -1.25, -0.25, 0.75, 1.75], 1.0e-9)
  end

  test "a height on the edge of two rows is in the lower, for all its last digits" do
    rows = fn heights ->
      heights
      |> Grid.offsets(:square, :both, 0.1)
      |> Enum.zip_with(heights, fn {_aside, climb}, height -> height + climb end)
    end

    # 0.1 + 0.2 is a little over 0.3, the edge of the third row and the fourth.
    assert_near(rows.([0, 0.1, 0.1 + 0.2, 0.3001]), [0.05, 0.05, 0.25, 0.35], 1.0e-9)
  end

  test "moves nothing where points take no room" do
    assert Grid.offsets([1, 1], :hex, :both, 0.0) == [{0.0, 0.0}, {0.0, 0.0}]
  end
end
