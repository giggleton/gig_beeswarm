defmodule GigBeeswarm.PackingTest do
  use ExUnit.Case, async: true

  alias GigBeeswarm.Packing

  # Golden: every place labelled so is beeswarm 0.4.0's own, which ggbeeswarm 0.7.3 packs with,
  # printed by its `swarmx()` for circles one unit wide in the image
  # `giggly-r:ggplot2-4.0.3-ggbeeswarm`. Only a change in how beeswarm packs moves one.

  @heights [4.41, 5.03, 3.48, 3.64, 6.18, 4.07, 6.32, 5.62, 4.95, 4, 4.17, 4.65, 5, 3, 3, 4]

  # The heights' offsets, in the table's order, packed in the order `sorter` puts them in.
  defp packed(layout, side, sorter) do
    ordered =
      @heights
      |> Enum.with_index()
      |> sorted(sorter)

    ordered
    |> Enum.map(fn {height, _index} -> {height, 1} end)
    |> Packing.offsets(layout, side)
    |> Enum.zip(ordered)
    |> Enum.sort_by(fn {_offset, {_height, index}} -> index end)
    |> Enum.map(fn {offset, _circle} -> offset end)
  end

  defp sorted(circles, :none), do: circles

  defp sorted(circles, sorter),
    do: Enum.sort_by(circles, fn {height, _index} -> height end, sorter)

  defp assert_offsets(offsets, expected) do
    assert length(offsets) == length(expected)

    offsets
    |> Enum.zip(expected)
    |> Enum.each(fn {offset, value} -> assert_in_delta offset, value, 1.0e-9 end)
  end

  # Every pair of circles that overlap by more than rounding.
  defp overlapping(circles, offsets) do
    placed =
      circles
      |> Enum.zip(offsets)
      |> Enum.with_index()

    for {{{height, diameter}, offset}, index} <- placed,
        {{{other_height, other_diameter}, other_offset}, other_index} <- placed,
        index < other_index,
        apart = :math.sqrt((height - other_height) ** 2 + (offset - other_offset) ** 2),
        apart < (diameter + other_diameter) / 2 - 1.0e-6,
        do: {index, other_index}
  end

  # Circles crowded round one height, `diameters` in turn.
  defp crowd(count, diameters) do
    diameters
    |> Stream.cycle()
    |> Enum.zip_with(1..count, fn diameter, index ->
      {6 * :math.sin(index * 1.7) * :math.cos(index * 0.31), diameter}
    end)
  end

  describe "a swarm" do
    test "places circles in the order given, each as near the line as it can sit" do
      # Golden: priority = "ascending", "descending" and "none".
      assert_offsets(packed(:swarm, :both, :asc), [
        0.91208552230588547,
        2.9512037959340747,
        -0.87726848797845236,
        1.7683749084919418,
        0.8284926070883194,
        2.6712037959340749,
        -0.71414284285428486,
        0,
        1.7537505388059178,
        0,
        -2.7168788104803676,
        -0.75993420767853281,
        -1.6966839074382927,
        0,
        1,
        -1.7314347481409573
      ])

      assert_offsets(packed(:swarm, :both, :desc), [
        -2.298168957473016,
        0.093260402123093278,
        1.385357051320169,
        -1.2650312722699835,
        0.99015150355892501,
        0.57795380634279092,
        0,
        -0.71414284285428486,
        -1.4565039409729836,
        2.7894942082657979,
        -0.41703363076382904,
        2.0295600005872649,
        1.0928103008275052,
        0,
        -2.0334061807619253,
        -3.2102544797789014
      ])

      assert_offsets(packed(:swarm, :both, :none), [
        0,
        0.7846018098373212,
        0.36755951898978168,
        -0.63804388563797088,
        0,
        1.1749627639671596,
        0.99015150355892501,
        -0.8284926070883194,
        -1.5708537052070182,
        -1.8831036051269376,
        2.1699502010737794,
        -2.6430378128054706,
        2.7277135917691533,
        1.244828006968234,
        -1.4064187941299124,
        3.1553942634131902
      ])
    end

    test "keeps to one side of the line, the other side its mirror image" do
      # Golden: side = 1.
      after_line = [
        5.7329747148283783,
        4.0472143897608301,
        1.8772684879784522,
        2.8643855023186973,
        0,
        3.7672143897608303,
        1.7687538408929029,
        1.054610998038618,
        0.31224989991991942,
        0,
        4.7622018268674502,
        1.7599342076785329,
        2.6966839074382927,
        0,
        1,
        1
      ]

      assert_offsets(packed(:swarm, :after, :asc), after_line)

      assert_offsets(
        packed(:swarm, :before, :asc),
        Enum.map(after_line, fn offset -> -offset end)
      )
    end
  end

  describe "a compact swarm" do
    test "places next whichever circle can sit nearest the line" do
      # Golden: compact = TRUE, priority = "ascending" and "none".
      assert_offsets(packed(:compact_swarm, :both, :asc), [
        -0.91208552230588547,
        -1.6966873321432066,
        0.87726848797845236,
        -1.7683749084919418,
        0,
        2.8290787217640587,
        -0.99015150355892501,
        0.8284926070883194,
        2.1437816303096371,
        0,
        -2.6163725499980961,
        1.0715975227111847,
        0,
        0,
        -1,
        1.8315317303897176
      ])

      assert_offsets(packed(:compact_swarm, :both, :none), [
        0,
        0.7846018098373212,
        -0.87726848797845236,
        0.76837490849194168,
        0,
        1.6712037959340749,
        0.99015150355892501,
        -1.5920050548146993,
        2.1461774794155914,
        2.668750787308416,
        -1.6010778551463551,
        -2.4783463431248074,
        -0.80740324497737814,
        0,
        1.5367498169838834,
        -3.2382805508033403
      ])
    end

    test "keeps to one side of the line, the other side its mirror image" do
      # Golden: compact = TRUE, side = 1.
      after_line = [
        4.5899312744965366,
        1.9965840090989588,
        0.87726848797845236,
        2.7644840335649659,
        0,
        5.5303567101372364,
        1.5426354499426043,
        0.8284926070883194,
        2.9933788726491279,
        0,
        3.6191583865356085,
        1.0715975227111847,
        0,
        0,
        1.7545369759569047,
        1.8315317303897176
      ]

      assert_offsets(packed(:compact_swarm, :after, :asc), after_line)

      assert_offsets(
        packed(:compact_swarm, :before, :asc),
        Enum.map(after_line, fn offset -> -offset end)
      )
    end
  end

  test "sets equal circles in a row, turn and turn about from the higher side" do
    # Golden: five heights of 0.
    circles = List.duplicate({0, 1}, 5)
    assert_offsets(Packing.offsets(circles, :swarm, :both), [0, 1, -1, 2, -2])
    assert_offsets(Packing.offsets(circles, :compact_swarm, :both), [0, 1, -1, 2, -2])
  end

  test "sets circles half their two diameters apart" do
    assert_offsets(Packing.offsets([{0, 1}, {0, 3}, {0, 1}], :swarm, :both), [0, 2, -1])
  end

  test "overlaps no two circles of any sizes, by either layout, on any side" do
    circles = crowd(150, [1, 0.4, 2.5, 0])

    for layout <- [:swarm, :compact_swarm], side <- [:both, :after, :before] do
      assert overlapping(circles, Packing.offsets(circles, layout, side)) == []
    end
  end

  test "keeps every circle to its side" do
    circles = crowd(80, [1, 2])

    for layout <- [:swarm, :compact_swarm] do
      assert Enum.min(Packing.offsets(circles, layout, :after)) == 0
      assert Enum.max(Packing.offsets(circles, layout, :before)) == 0
    end
  end

  test "leaves circles of no width on the line" do
    assert Packing.offsets([{0, 0}, {0, 0.0}], :swarm, :both) == [0.0, 0.0]
    assert Packing.offsets([{0, 0}, {0, 0}], :compact_swarm, :after) == [0.0, 0.0]
  end

  test "places nothing where there is nothing to place" do
    assert Packing.offsets([], :swarm, :both) == []
  end
end
