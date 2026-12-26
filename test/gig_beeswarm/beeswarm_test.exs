defmodule GigBeeswarm.BeeswarmTest do
  use ExUnit.Case, async: true

  alias GigBeeswarm.Beeswarm
  alias Giggly.{DataFrame, Geom, Plot}

  # Where points are drawn is read off the drawing, which alone knows the panel's size: each
  # circle's middle and radius, in points, to the hundredth SVG holds.

  @hundredth 0.011

  # A point's drawn size at its defaults, a radius of 1.95 and an outline 0.71 wide before rounding.
  @diameter 4.6183

  # Golden: every place labelled so is ggbeeswarm 0.7.3's own on ggplot2 4.0.3, printed by
  # `layer_data()` of its `geom_beeswarm()` in the image `giggly-r:ggplot2-4.0.3-ggbeeswarm`. Only a
  # change in how ggbeeswarm places points moves one.

  # Nine rows at one value, in a group beside another, as the goldens were drawn from.
  @row %{
    "group" => List.duplicate("a", 9) ++ ["b", "b"],
    "value" => List.duplicate(5, 9) ++ [0, 10]
  }

  defp circles(plot, size \\ [width: 640, height: 480]) do
    svg =
      plot
      |> Giggly.to_svg(size)
      |> IO.iodata_to_binary()

    ~r/<circle cx='([^']+)' cy='([^']+)' r='([^']+)'/
    |> Regex.scan(svg, capture: :all_but_first)
    |> Enum.map(fn numbers ->
      [across, down, radius] = Enum.map(numbers, fn number -> parsed(number) end)
      %{across: across, down: down, radius: radius}
    end)
  end

  defp parsed(number) do
    {value, ""} = Float.parse(number)
    value
  end

  defp plot(table, mapping \\ %{x: :group, y: :value}), do: Plot.new(table, mapping)

  # How far each point is moved, right and down, from where a plain point is drawn.
  defp moves(plot, mapping \\ %{}, options) do
    swarmed = circles(GigBeeswarm.geom_beeswarm(plot, mapping, options))
    plain = circles(Plot.geom_point(plot, mapping, Keyword.take(options, [:position, :size])))

    Enum.zip_with(swarmed, plain, fn swarmed, plain ->
      {swarmed.across - plain.across, swarmed.down - plain.down}
    end)
  end

  defp across(moves), do: Enum.map(moves, fn {across, _down} -> across end)

  # The first group's moves in the axis's units, its points set a tenth of one apart.
  defp row_moves(options) do
    plain = circles(Plot.geom_point(plot(@row)))
    unit = List.last(plain).across - hd(plain).across

    @row
    |> plot()
    |> moves(Keyword.put_new(options, :spacing, 0.1 * unit / @diameter))
    |> Enum.take(9)
    |> Enum.map(fn {across, _down} -> across / unit end)
  end

  defp assert_near(numbers, expected, within) do
    assert length(numbers) == length(expected)

    numbers
    |> Enum.zip(expected)
    |> Enum.each(fn {number, value} -> assert_in_delta number, value, within end)
  end

  # Whether any two points overlap by more than the hundredths they are drawn to.
  defp overlap?(circles, outline \\ 0.71) do
    numbered = Enum.with_index(circles)

    Enum.any?(
      for {one, index} <- numbered, {other, other_index} <- numbered, index < other_index do
        apart = :math.sqrt((one.across - other.across) ** 2 + (one.down - other.down) ** 2)
        apart < one.radius + other.radius + outline - 0.03
      end
    )
  end

  defp crowd(count) do
    %{
      "group" => List.duplicate("a", count),
      "value" =>
        Enum.map(1..count, fn index -> :math.sin(index * 1.7) * :math.cos(index * 0.3) end),
      "weight" => Enum.map(1..count, fn index -> rem(index, 5) end)
    }
  end

  describe "the spacing" do
    test "sets points touching at any size of plot" do
      for size <- [[width: 320, height: 240], [width: 1200, height: 500]] do
        plain = circles(Plot.geom_point(plot(crowd(60))), size)
        swarmed = circles(GigBeeswarm.geom_beeswarm(plot(crowd(60))), size)
        assert overlap?(plain)
        refute overlap?(swarmed)
      end

      pair = plot(%{"group" => ["a", "a"], "value" => [5, 5]})
      assert_near(across(moves(pair, [])), [0, @diameter], @hundredth)
    end

    test "sets them further apart or closer by its multiple" do
      pair = plot(%{"group" => ["a", "a"], "value" => [5, 5]})
      assert_near(across(moves(pair, spacing: 2)), [0, 2 * @diameter], @hundredth)
      assert_near(across(moves(pair, spacing: 0.5)), [0, @diameter / 2], @hundredth)
    end

    test "gives each point the room its own size needs" do
      drawn =
        crowd(60)
        |> plot()
        |> GigBeeswarm.geom_beeswarm(%{size: :weight}, show_legend: false)
        |> circles()

      assert drawn |> Enum.uniq_by(fn circle -> circle.radius end) |> length() == 5
      refute overlap?(drawn)
    end

    test "counts a point's outline, and none where it has none" do
      pair = plot(%{"group" => ["a", "a"], "value" => [5, 5]})

      for {stroke, outline} <- [{0, 0.0}, {:none, 0.0}, {3, 4.25}] do
        [first, second] = circles(GigBeeswarm.geom_beeswarm(pair, stroke: stroke, size: 4))
        assert_in_delta second.across - first.across, 2 * first.radius + outline, 0.03
      end
    end
  end

  describe "the method" do
    test "packs the points of each position, nearer the middle where compact" do
      table = plot(crowd(60))
      swarm = across(moves(table, []))
      compact = across(moves(table, method: :compact_swarm))

      total = fn moves -> moves |> Enum.map(fn move -> abs(move) end) |> Enum.sum() end
      assert total.(compact) < total.(swarm)
      refute overlap?(circles(GigBeeswarm.geom_beeswarm(table, method: :compact_swarm)))
    end
  end

  describe "the side" do
    test "is both, or the one named" do
      assert_near(row_moves([]), [0, 0.1, -0.1, 0.2, -0.2, 0.3, -0.3, 0.4, -0.4], 1.0e-3)
      assert_near(row_moves(side: :after), Enum.map(0..8, fn turn -> turn / 10 end), 1.0e-3)
      assert_near(row_moves(side: :before), Enum.map(0..8, fn turn -> -turn / 10 end), 1.0e-3)
    end
  end

  describe "the priority" do
    # Values close enough to touch, two of them closest, in no order.
    @close %{
      "group" => List.duplicate("a", 5),
      "value" => [5.02, 5, 5.031, 5.03, 5.04]
    }

    defp middle(options) do
      moves =
        @close
        |> plot()
        |> Plot.lims(y: {0, 10})
        |> moves(options)

      Enum.find_index(moves, fn {across, _down} -> abs(across) < @hundredth end)
    end

    test "puts the lowest value in the middle, or the highest, or the table's first" do
      assert middle([]) == 1
      assert middle(priority: :descending) == 4
      assert middle(priority: :none) == 0
    end

    test "puts the value where most lie in the middle" do
      assert middle(priority: :density) in [2, 3]
    end

    test "smooths the values by the density's own bandwidth to find where most lie" do
      # Golden: priority = "density". Smoothed twice as much, most would lie at 3.8.
      moves =
        %{"group" => List.duplicate("a", 7), "value" => [1.2, 1.7, 3.3, 3.8, 6, 6, 8.1]}
        |> plot()
        |> moves(priority: :density, spacing: 20)

      assert Enum.find_index(across(moves), fn move -> abs(move) < @hundredth end) == 2
    end

    test "puts any in the middle, the same for the same seed" do
      middles = Enum.map(1..12, fn seed -> middle(priority: :random, seed: seed) end)
      assert middles == Enum.map(1..12, fn seed -> middle(priority: :random, seed: seed) end)
      assert length(Enum.uniq(middles)) > 2
    end

    test "takes a lone point by its density as by any other" do
      alone = plot(%{"group" => ["a", "b"], "value" => [1, 2]})
      assert_near(across(moves(alone, priority: :density)), [0, 0], @hundredth)
    end
  end

  describe "the corral" do
    # Golden: corral.width = .45, whose edges no point of the row meets.
    test "gathers the points outside it at its edges" do
      assert_near(
        row_moves(corral: :gutter, corral_width: 0.45),
        [0, 0.1, -0.1, 0.2, -0.2, 0.225, -0.225, 0.225, -0.225],
        1.0e-3
      )

      assert_near(
        row_moves(corral: :gutter, corral_width: 0.45, side: :after),
        [0, 0.1, 0.2, 0.3, 0.4, 0.45, 0.45, 0.45, 0.45],
        1.0e-3
      )
    end

    test "carries the points outside it on from its other edge" do
      assert_near(
        row_moves(corral: :wrap, corral_width: 0.45),
        [0, 0.1, -0.1, 0.2, -0.2, -0.15, 0.15, -0.05, 0.05],
        1.0e-3
      )

      assert_near(
        row_moves(corral: :wrap, corral_width: 0.45, side: :after),
        [0, 0.1, 0.2, 0.3, 0.4, 0.05, 0.15, 0.25, 0.35],
        1.0e-3
      )
    end

    test "leaves out the points outside it" do
      drawn = fn options ->
        @row
        |> plot()
        |> GigBeeswarm.geom_beeswarm([corral: :omit] ++ options)
        |> circles()
      end

      all = drawn.([])
      assert Enum.count(all) == 11

      # A corral three points wide holds the row's middle point and one each side.
      [middle, _higher, _lower | _rest] = all
      width = 3 * @diameter / (List.last(all).across - middle.across)
      assert drawn.(corral_width: width) == Enum.take(all, 3) ++ Enum.take(all, -2)
    end

    test "puts the points outside it anywhere within it, the same for the same seed" do
      placed = fn seed -> row_moves(corral: :random, corral_width: 0.45, seed: seed) end
      {inside, outside} = Enum.split(placed.(1), 5)

      assert_near(inside, [0, 0.1, -0.1, 0.2, -0.2], 1.0e-3)
      assert Enum.all?(outside, fn move -> abs(move) <= 0.2251 end)
      assert length(Enum.uniq(outside)) == 4
      assert placed.(1) == placed.(1)
      refute placed.(1) == placed.(2)
    end

    test "is 0.9 of the space between two positions wide unless given" do
      moves = row_moves(corral: :gutter, spacing: 1000)
      assert_near(moves, [0, 0.45, -0.45, 0.45, -0.45, 0.45, -0.45, 0.45, -0.45], 1.0e-3)
    end

    test "carries points on from the middle where they are on the lower side" do
      moves = row_moves(corral: :wrap, corral_width: 0.45, side: :before)
      assert_near(moves, [0, -0.1, -0.2, -0.3, -0.4, -0.05, -0.15, -0.25, -0.35], 1.0e-3)
    end

    test "keeps points moved up and down between its edges" do
      table = plot(@row, %{x: :value, y: :group})
      plain = circles(Plot.geom_point(table))
      unit = hd(plain).down - List.last(plain).down

      moves =
        table
        |> moves(
          spacing: 0.1 * unit / @diameter,
          corral: :gutter,
          corral_width: 0.25,
          side: :after
        )
        |> Enum.take(9)
        |> Enum.map(fn {_across, down} -> -down / unit end)

      assert_near(moves, [0, 0.1, 0.2, 0.25, 0.25, 0.25, 0.25, 0.25, 0.25], 1.0e-3)
    end

    test "leaves a point at an infinite position where it is" do
      %{"place" => [1, 1, :infinity], "value" => [5, 5, 5]}
      |> plot(%{x: :place, y: :value})
      |> moves(orientation: :x, corral: :gutter)
      |> List.last()
      |> then(fn move -> assert move == {0.0, 0.0} end)
    end

    test "is on the lower side where the points are" do
      moves = row_moves(corral: :gutter, corral_width: 0.45, side: :before)
      assert_near(moves, [0, -0.1, -0.2, -0.3, -0.4, -0.45, -0.45, -0.45, -0.45], 1.0e-3)
    end
  end

  describe "the points packed together" do
    @pairs %{
      "group" => ["a", "a", "a", "a"],
      "value" => [5, 5, 5, 5],
      "side" => ["u", "v", "u", "v"]
    }

    test "are all those at a position, whatever their group" do
      moves = moves(plot(@pairs), %{color: :side}, [])

      assert_near(
        across(Enum.take(moves, 4)),
        [0, 1, -1, 2] |> Enum.map(fn turn -> turn * @diameter end),
        2 * @hundredth
      )
    end

    test "are each group's where dodged" do
      moves = moves(plot(@pairs), %{color: :side}, position: {:dodge, width: 0.8})
      assert_near(across(Enum.take(moves, 4)), [0, 0, @diameter, @diameter], 2 * @hundredth)
    end
  end

  describe "the axis moved across" do
    @across %{"group" => ["a", "a", "a"], "value" => [5, 5, 5]}

    test "is y where y is the one discrete axis, points going up first" do
      moves = moves(plot(@across, %{x: :value, y: :group}), [])
      assert_near(across(moves), [0, 0, 0], @hundredth)

      assert_near(
        Enum.map(moves, fn {_across, down} -> down end),
        [0, -@diameter, @diameter],
        @hundredth
      )
    end

    test "packs points by how far apart their values are across, where they run across" do
      count = 60

      refute crowd(count)
             |> plot(%{x: :value, y: :group})
             |> GigBeeswarm.geom_beeswarm()
             |> circles()
             |> overlap?()
    end

    test "keeps points touching where it is stretched and shown reversed" do
      table = %{"place" => [1, 1, 1, 2], "value" => [5, 5, 5, 6]}

      sideways =
        table
        |> plot(%{x: :place, y: :value})
        |> Plot.coord_transform(x: :sqrt, reverse: :x)
        |> moves(side: :after)

      assert_near(across(sideways), [0, -@diameter, -2 * @diameter, 0], @hundredth)

      upward =
        table
        |> plot(%{x: :value, y: :place})
        |> Plot.coord_transform(y: :sqrt, reverse: :y)
        |> moves(side: :after, orientation: :y)

      assert_near(
        Enum.map(upward, fn {_across, down} -> down end),
        [0, @diameter, 2 * @diameter, 0],
        @hundredth
      )
    end

    test "is y over two continuous axes where orientation says so, and dodging goes along it" do
      table = %{"place" => [1, 1], "value" => [5, 5], "side" => ["u", "v"]}

      [first, second | _keys] =
        table
        |> plot(%{x: :value, y: :place, color: :side})
        |> GigBeeswarm.geom_beeswarm(orientation: :y, position: {:dodge, width: 0.8})
        |> circles()

      assert first.across == second.across
      assert first.down - second.down > 10 * @diameter
    end

    test "goes by which way positions rise where the panel shows them reversed" do
      moves =
        %{"place" => [1, 1, 1, 2], "value" => [5, 5, 5, 6]}
        |> plot(%{x: :place, y: :value})
        |> Plot.coord_cartesian(reverse: :x)
        |> moves(corral: :gutter, corral_width: 0.0001)

      # The corral is no wider than a hair, so every point is gathered to the middle.
      assert_near(across(moves), [0, 0, 0, 0], 0.05)

      reversed =
        %{"place" => [1, 1, 1, 2], "value" => [5, 5, 5, 6]}
        |> plot(%{x: :place, y: :value})
        |> Plot.coord_cartesian(reverse: :x)
        |> moves(side: :after)

      assert_near(across(reversed), [0, -@diameter, -2 * @diameter, 0], @hundredth)
    end

    test "keeps points touching where the coordinates stretch it but keep it straight" do
      moves =
        %{"place" => [1, 1, 1, 2], "value" => [5, 5, 5, 6]}
        |> plot(%{x: :place, y: :value})
        |> Plot.coord_transform(x: :sqrt)
        |> moves([])

      assert_near(across(moves), [0, @diameter, -@diameter, 0], @hundredth)
    end
  end

  # Golden: the places of the circles ggbeeswarm 0.7.3 draws at `cex = 4`, read off its SVG, the
  # drawing 960 by 768. Ours are the same at the spacing that sets points as far apart there.
  describe "coordinates that bend the axis moved across" do
    @bent %{
      "group" => ["a", "a", "a", "a", "a", "b", "b", "b", "b"],
      "value" => [5, 5, 5, 5, 6, 0, 10, 9, 9]
    }

    defp assert_bent(plot, across, down) do
      circles = circles(plot, width: 960, height: 768)

      assert_near(Enum.map(circles, fn circle -> circle.across end), across, @hundredth)
      assert_near(Enum.map(circles, fn circle -> circle.down end), down, @hundredth)
    end

    test "bend the finished swarm round the circle" do
      @bent
      |> plot()
      |> GigBeeswarm.geom_beeswarm(spacing: 4.35)
      |> Plot.coord_radial()
      |> assert_bent(
        [487.79, 481.38, 488.51, 469.63, 507.67, 368.48, 169.64, 189.52, 188.28],
        [297.43, 321.79, 272.25, 344.07, 300.29, 283.13, 311.72, 308.86, 265.37]
      )
    end

    test "bend it where it runs along the radius, whichever axis is moved across" do
      across = [372.31, 372.31, 372.31, 372.31, 339.72, 417.58, 327.03, 250.85, 244.77]
      down = [341.97, 350.01, 333.93, 358.04, 332.40, 127.50, 127.50, 176.46, 171.20]

      @bent
      |> plot()
      |> GigBeeswarm.geom_beeswarm(spacing: 4.35)
      |> Plot.coord_radial(theta: :y)
      |> assert_bent(across, down)

      @bent
      |> plot(%{x: :value, y: :group})
      |> GigBeeswarm.geom_beeswarm(spacing: 4.35)
      |> Plot.coord_radial()
      |> assert_bent(across, down)
    end

    test "keep to the corral before they bend it" do
      @bent
      |> plot()
      |> GigBeeswarm.geom_beeswarm(spacing: 4.35, corral: :gutter, corral_width: 0.1)
      |> Plot.coord_radial()
      |> assert_bent(
        [487.79, 484.44, 488.91, 484.44, 507.67, 368.48, 169.64, 189.52, 187.58],
        [297.43, 312.83, 281.70, 312.83, 300.29, 283.13, 311.72, 308.86, 281.70]
      )
    end

    # One group lies where the circle runs level, so its ends alone would seem to be a straight line.
    test "bend a lone group's swarm too" do
      %{"group" => ["a", "a", "a", "a", "a"], "value" => [5, 5, 5, 5, 6]}
      |> plot()
      |> GigBeeswarm.geom_beeswarm(spacing: 3.986)
      |> Plot.coord_radial()
      |> assert_bent(
        [378.42, 376.33, 380.51, 374.34, 378.42],
        [291.75, 291.53, 291.53, 290.88, 492.64]
      )
    end

    # A half circle's panel is not square, so a move along the angle goes by its width alone.
    test "measure a move across by the panel's own width" do
      plot =
        %{"place" => [0, 0, 0, 1, 1], "value" => [5, 5, 5, 10, 10]}
        |> plot(%{x: :place, y: :value, group: :place})
        |> GigBeeswarm.geom_beeswarm(spacing: 5.483)
        |> Plot.geom_blank(data: %{"place" => [-0.4, 1.4], "value" => [-1, 11]})
        |> Plot.coord_radial(start: -:math.pi() / 2, end: :math.pi() / 2)

      assert_bent(plot, [267.03, 278.81, 256.54, 540.77, 559.21], [
        340.70,
        330.02,
        352.65,
        266.67,
        287.68
      ])
    end

    test "leave points where plain ones are on axes with no extent" do
      for corral <- [:none, :wrap] do
        moves =
          %{"place" => [1, 1, 1], "value" => [5, 5, 5]}
          |> plot(%{x: :place, y: :value})
          |> Plot.coord_radial(expand: false)
          |> moves(corral: corral)

        assert_near(across(moves), [0, 0, 0], @hundredth)
      end
    end

    test "leave a point at an infinite value where a plain one is" do
      moves =
        %{"group" => ["a", "a", "b"], "value" => [5, :infinity, 6]}
        |> plot()
        |> Plot.coord_radial()
        |> moves([])

      assert_near(across(moves), [0, 0, 0], @hundredth)
    end
  end

  describe "a grid" do
    # Values from 0 to 10, so the grid starts a hundredth of them, 0.1, below the lowest.
    @gridded %{
      "group" => ["a", "a", "a", "a", "b"],
      "value" => [0, 5, 5, 5, 10]
    }

    # How far a value of 10 is from one of 0, in points.
    defp ten(plot) do
      [lowest | _rest] = plain = circles(Plot.geom_point(plot))
      lowest.down - List.last(plain).down
    end

    # How high above the grid's start each point is, in cells.
    defp cells(plot, options) do
      values = ten(plot) / 10

      plot
      |> moves(options)
      |> Enum.zip_with(@gridded["value"], fn {_across, down}, value ->
        ((value + 0.1) * values - down) / @diameter
      end)
    end

    test "moves each value to the middle of its row, counted from below the layer's lowest" do
      rows = cells(plot(@gridded), method: :square)

      for row <- rows, do: assert_in_delta(row - floor(row), 0.5, 0.01)
      assert_in_delta hd(rows), 0.5, 0.01
    end

    test "is counted from the same place in every panel" do
      plot =
        @gridded
        |> Map.put("panel", [1, 2, 2, 2, 2])
        |> plot()
        |> Plot.facet_wrap(:panel)

      for row <- cells(plot, method: :square), do: assert_in_delta(row - floor(row), 0.5, 0.01)
    end

    test "is counted from the lowest value where values run down the panel" do
      plot = Plot.coord_cartesian(plot(@gridded), reverse: :y)
      plain = circles(Plot.geom_point(plot))
      swarmed = circles(GigBeeswarm.geom_beeswarm(plot, method: :square))
      start = (List.last(plain).down - hd(plain).down) / 100

      assert_in_delta hd(swarmed).down - hd(plain).down, @diameter / 2 - start, @hundredth
    end

    test "starts from the lowest row, whichever way values run, as a hex grid shows" do
      # The lowest row is a quarter of a point before the middle; the next, a quarter after it.
      for options <- [[], [reverse: :y]] do
        [lowest | _rest] = moves(Plot.coord_cartesian(plot(@gridded), options), method: :hex)
        assert_in_delta elem(lowest, 0), -@diameter / 4, @hundredth
      end
    end

    test "is counted without the infinite values, which stay where they are" do
      infinite =
        Map.update!(@gridded, "value", fn values -> List.replace_at(values, 3, :infinity) end)

      moves = moves(plot(infinite), method: :square)

      assert Enum.at(moves, 3) == {0.0, 0.0}
      assert Enum.take(moves, 1) == Enum.take(moves(plot(@gridded), method: :square), 1)
    end

    test "moves values across where they run across, its rows filling upward" do
      flipped =
        circles(
          GigBeeswarm.geom_beeswarm(plot(@gridded, %{x: :value, y: :group}), method: :square)
        )

      [_lowest, first, second, third, _highest] = flipped

      assert_near([second.across, third.across], [first.across, first.across], @hundredth)

      assert_near(
        [first.down - second.down, second.down - third.down],
        [@diameter, @diameter],
        @hundredth
      )
    end

    test "leaves values where they are where told to, moving points sideways alike" do
      moved = moves(plot(@gridded), method: :hex)
      kept = moves(plot(@gridded), method: :hex, preserve_data_axis: true)

      assert_near(across(kept), across(moved), @hundredth)
      assert_near(Enum.map(kept, fn {_across, down} -> down end), [0, 0, 0, 0, 0], @hundredth)
      refute Enum.all?(moved, fn {_across, down} -> abs(down) < 0.05 end)
    end

    test "fills its rows in the table's order, whatever the priority" do
      for priority <- [:ascending, :descending, :random] do
        moves =
          %{"group" => ["a", "a", "a", "b", "b"], "value" => [5.02, 5, 5.01, 0, 10]}
          |> plot()
          |> moves(method: :square, spacing: 20, priority: priority)
          |> Enum.take(3)

        assert_near(across(moves), [-20 * @diameter, 0, 20 * @diameter], 2 * @hundredth)
      end
    end

    test "has cells as wide as the widest point, spaced" do
      drawn =
        %{"group" => ["a", "a", "a"], "value" => [5, 5, 5], "weight" => [1, 2, 1]}
        |> plot()
        |> GigBeeswarm.geom_beeswarm(%{size: :weight},
          show_legend: false,
          method: :square,
          spacing: 2
        )
        |> circles()

      [first, second, third] = drawn
      wide = 2 * (2 * second.radius + 0.71)

      assert_near(
        [second.across - first.across, third.across - second.across],
        [wide, wide],
        0.05
      )
    end

    test "keeps to a corral" do
      moves = moves(plot(@gridded), method: :center, corral: :gutter, corral_width: 0.0001)
      assert_near(across(moves), [0, 0, 0, 0, 0], 0.05)
    end

    # Golden: ggbeeswarm's own circles at `cex = 4`, as those of the bent swarms above. The blank
    # points hold the axes ggbeeswarm would widen for the points it moves.
    test "is bent with the axes, its values moved before" do
      %{"place" => [0, 0, 0, 0, 1, 1, 1], "value" => [5, 5, 5.1, 6, 0, 10, 10]}
      |> plot(%{x: :place, y: :value, group: :place})
      |> GigBeeswarm.geom_beeswarm(method: :square, spacing: 4.35)
      |> Plot.geom_blank(data: %{"place" => [-0.4, 1.4], "value" => [-1, 11]})
      |> Plot.coord_radial()
      |> assert_bent([478.54, 481.78, 479.33, 497.85, 343.18, 174.45, 180.31], [
        255.22,
        279.97,
        304.81,
        279.71,
        281.24,
        278.56,
        233.83
      ])
    end
  end

  describe "a point that is not packed" do
    test "is left out where its value is missing, and takes no room" do
      table = %{"group" => ["a", "a", "a"], "value" => [5, nil, 5]}
      assert_near(across(moves(plot(table), [])), [0, @diameter], @hundredth)
    end

    test "takes no room where it is not drawn for want of a size" do
      table = %{
        "group" => ["a", "a", "a", "a"],
        "value" => [5, 5, 5, 5],
        "weight" => [2, nil, 2, 1]
      }

      drawn =
        table
        |> plot()
        |> GigBeeswarm.geom_beeswarm(%{size: :weight}, show_legend: false, priority: :none)
        |> circles()

      assert [first, second, _third] = drawn
      assert_in_delta second.across - first.across, 2 * first.radius + 0.71, 0.03
    end

    test "takes no room where it is not drawn for want of a shape" do
      table = %{
        "group" => ["a", "a", "a"],
        "value" => [5, 5, 5],
        "kind" => ["u", nil, "u"]
      }

      drawn =
        table
        |> plot()
        |> GigBeeswarm.geom_beeswarm(%{shape: :kind}, show_legend: false, priority: :none)
        |> circles()

      assert [first, second] = drawn
      assert_in_delta second.across - first.across, @diameter, @hundredth
    end

    test "stays at the panel's edge where its value is infinite" do
      table = %{"group" => ["a", "a", "a", "a"], "value" => [5, :infinity, 5, :infinity]}
      moves = moves(plot(table), [])

      assert_near(across(moves), [0, 0, @diameter, 0], @hundredth)
      assert Enum.all?(moves, fn {_across, down} -> down == 0 end)
    end
  end

  test "draws nothing for a layer with no rows" do
    assert circles(GigBeeswarm.geom_beeswarm(plot(%{"group" => ["a"], "value" => [nil]}))) == []
  end

  test "draws nothing in a panel given no rows" do
    # Giggly 0.5.0 gives a geom no such panel, so it is asked directly.
    frame = DataFrame.new(x: [], y: [])
    assert Geom.draw_panel(Geom.new(Beeswarm, []), frame, :no_context) == []
  end

  test "draws a legend's key as a point's" do
    keys = fn plot -> plot |> circles() |> Enum.take(-2) end
    table = plot(@pairs)

    # Points of 12 are larger than a key, which grows to hold them.
    for options <- [[], [size: 12]] do
      assert keys.(GigBeeswarm.geom_beeswarm(table, %{color: :side}, options)) ==
               keys.(Plot.geom_point(table, %{color: :side}, options))
    end
  end

  test "refuses a layer with no y, naming it" do
    error =
      assert_raise ArgumentError, fn ->
        %{"value" => [1, 2]}
        |> plot(%{x: :value})
        |> GigBeeswarm.geom_beeswarm()
        |> Giggly.to_svg()
      end

    assert error.message =~ "y"
    assert error.message =~ "geom_beeswarm"
  end

  test "refuses an option it cannot place points by, naming the value" do
    for {option, value} <- [
          method: :hexagon,
          spacing: 0,
          spacing: "wide",
          side: 1,
          priority: :size,
          corral: :fence,
          corral_width: 0,
          preserve_data_axis: :yes,
          orientation: :z,
          seed: 1.5
        ] do
      error =
        assert_raise NimbleOptions.ValidationError, fn ->
          GigBeeswarm.geom_beeswarm(plot(@row), [{option, value}])
        end

      assert error.message =~ inspect(value)
    end
  end
end
