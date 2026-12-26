defmodule GigBeeswarm.QuasirandomTest do
  use ExUnit.Case, async: true

  alias GigBeeswarm.{Density, Quasirandom}
  alias Giggly.{DataFrame, Plot}

  # Golden: every place labelled so is ggbeeswarm 0.7.3's own on ggplot2 4.0.3, printed by
  # `layer_data()` of its `geom_quasirandom()` in the image `giggly-r:ggplot2-4.0.3-ggbeeswarm`. Only
  # a change in how ggbeeswarm places points moves one.

  @rounded 1.0e-5

  @values [4.41, 5.03, 3.48, 3.64, 6.18, 4.07, 6.32, 5.62, 4.95, 4, 4.17, 4.65, 5, 3, 3, 4]
  @groups List.duplicate("a", 12) ++ List.duplicate("b", 4)

  defp layer(table, mapping, options) do
    table
    |> Plot.new(mapping)
    |> Plot.layer(position: {Quasirandom, options})
    |> Giggly.layer_data()
  end

  defp across(groups, values, options \\ []) do
    %{"group" => groups, "value" => values}
    |> layer(%{x: :group, y: :value}, options)
    |> DataFrame.pull(:x)
  end

  # `within` is a millionth of a millionth for a place R printed in full, and a hundred-thousandth
  # for one it printed to five places.
  defp assert_places(places, expected, within \\ 1.0e-12) do
    assert Enum.count(places) == Enum.count(expected)

    places
    |> Enum.zip(expected)
    |> Enum.each(fn {place, value} -> assert_in_delta place, value, within end)
  end

  describe "the quasirandom method" do
    test "places each group's points within its density as ggbeeswarm does" do
      # Golden: geom_quasirandom().
      assert_places(across(@groups, @values), [
        0.91983634227407074,
        1.0324567775077322,
        1,
        0.86643617545905449,
        1.1351011903696031,
        0.70260896905588566,
        0.86789798379792349,
        0.95207659530058841,
        0.7538312986911182,
        1.1899931774440684,
        1.0990138241212641,
        1.2097103092165495,
        1.8494742775515232,
        2,
        1.8000122363887976,
        2.1017705059854332
      ])
    end

    test "takes a bandwidth, a number of places and a width as ggbeeswarm does" do
      # Golden: geom_quasirandom(bandwidth = 2, nbins = 40, width = .3).
      assert_places(across(@groups, @values, bandwidth: 2, bins: 40, width: 0.3), [
        0.92504535356821505,
        1.0342766257357665,
        1,
        0.88016523263434099,
        1.097244265192475,
        0.78546043515404707,
        0.91224034055953751,
        0.91877866681373743,
        0.75493680474654656,
        1.1403263564484341,
        1.0732382717545221,
        1.2222478805348724,
        1.8416531434792636,
        2,
        1.8623934863552423,
        2.145719637477697
      ])
    end

    test "spreads equal values evenly, in the table's order" do
      # Golden: four rows at 7, and three at 0, where the bandwidth falls back on the values' own
      # size and on 1.
      assert_places(across(List.duplicate("a", 4), [7, 7, 7, 7]), [1, 0.8, 1.2, 0.7])
      assert_places(across(List.duplicate("a", 3), [0, 0, 0]), [1, 0.8, 1.2])
    end

    test "spreads values mostly equal by their deviation, their quartiles being one" do
      # Golden: five rows at 1 and one at 9.
      assert_places(across(List.duplicate("a", 6), [1, 1, 1, 1, 1, 9]), [
        1,
        0.80000371660198955,
        1.1999962833980105,
        0.70000557490298432,
        1.0999981416990052,
        0.98000037166019249
      ])
    end

    test "spreads equal values whose mean is rounded as any equal values" do
      # Golden: three rows at 0.1.
      assert_places(across(List.duplicate("a", 3), [0.1, 0.1, 0.1]), [1, 0.8, 1.2])
    end

    test "goes by the values, not by where they stand in the table" do
      values = [0, 1, 2, 10]
      group = List.duplicate("a", 4)
      assert_places(across(group, values), Enum.reverse(across(group, Enum.reverse(values))))
    end

    test "leaves a lone point in the middle" do
      assert across(["a", "b"], [3, 4]) == [1.0, 2.0]
    end
  end

  describe "the default width" do
    # Two points whose densities are equal move by nothing and by half the width.
    defp numbered(places, options \\ []) do
      groups = Enum.flat_map(places, fn place -> [place, place] end)
      values = Enum.flat_map(places, fn _place -> [1, 2] end)

      %{"group" => groups, "value" => values}
      |> layer(%{x: :group, y: :value}, options)
      |> DataFrame.pull(:x)
    end

    test "is 0.4 of the smallest space between two groups" do
      # Golden: groups at 1, 5 and 6, and at 0 and 10, two values each.
      assert_places(numbered([1, 5, 6]), [1, 0.8, 5, 4.8, 6, 5.8], @rounded)
      assert_places(numbered([0, 10]), [0, -2, 10, 8], @rounded)
      assert_places(numbered([6, 1, 5]), [6, 5.8, 1, 0.8, 5, 4.8], @rounded)
    end

    test "is 0.4 where one group stands alone" do
      # Golden: two values at 10.
      assert_places(numbered([10]), [10, 9.8], @rounded)
    end

    test "takes no account of a space that is rounding error" do
      # Golden: groups at 1, 1 + 1e-10 and 3, two values each.
      assert_places(numbered([1, 1 + 1.0e-10, 3]), [1, 0.6, 1, 0.6, 3, 2.6], @rounded)
    end

    test "gives way to a width given, in the axis's units" do
      # Golden: groups at 0, 10 and 20, width = 2.
      assert_places(numbered([0, 10, 20], width: 2), [0, -1, 10, 9, 20, 19], @rounded)
    end

    test "is each panel's own" do
      # Golden: groups at 0 and 10 in one panel, 0 and 1 in the other.
      places =
        %{
          "group" => [0, 0, 10, 10, 0, 0, 1, 1],
          "value" => [1, 2, 1, 2, 1, 2, 1, 2],
          "panel" => ["p", "p", "p", "p", "q", "q", "q", "q"]
        }
        |> Plot.new(%{x: :group, y: :value})
        |> Plot.layer(position: Quasirandom)
        |> Plot.facet_wrap(:panel)
        |> Giggly.layer_data()
        |> DataFrame.pull(:x)

      assert_places(places, [0, -2, 10, 8, 0, -0.2, 1, 0.8], @rounded)
    end

    test "is wider in a panel missing the group between two others" do
      # Golden: groups a and c in one panel and a, b and c in the other, two values each.
      places =
        %{
          "group" => ["a", "a", "c", "c", "a", "a", "b", "b", "c", "c"],
          "value" => [1, 2, 1, 2, 1, 2, 1, 2, 1, 2],
          "panel" => List.duplicate("p", 4) ++ List.duplicate("q", 6)
        }
        |> Plot.new(%{x: :group, y: :value})
        |> Plot.layer(position: Quasirandom)
        |> Plot.facet_wrap(:panel)
        |> Giggly.layer_data()
        |> DataFrame.pull(:x)

      assert_places(places, [1, 0.6, 3, 2.6, 1, 0.8, 2, 1.8, 3, 2.8], @rounded)
    end
  end

  describe "dodging" do
    @sides Enum.take(Stream.cycle(["u", "v"]), 12) ++ ["u", "v", "v", "v"]

    defp sides(options) do
      %{"group" => @groups, "value" => @values, "side" => @sides}
      |> layer(%{x: :group, y: :value, color: :side}, options)
      |> DataFrame.pull(:x)
    end

    test "sets a position's groups side by side, each spread within its own density" do
      # Golden: geom_quasirandom(aes(colour = s), dodge.width = .8), in the table's order.
      assert_places(sides(dodge_width: 0.8), [
        0.87956752563372664,
        1.2223561491503188,
        0.8,
        1.2,
        0.83568663689151068,
        1.2764853065689634,
        0.7643502679733809,
        1.1814617109223402,
        0.72149775502790181,
        1.120075378245728,
        0.72434633321489572,
        1.1321892928331461,
        1.8,
        2.2,
        2.1200000585218381,
        2.2399999707391487
      ])
    end

    test "spreads the groups at a position together where no width is given" do
      assert_places(sides([]), across(@groups, @values))
    end

    test "sets the groups in their own order, whichever comes first in the table" do
      # The first test's rows, last first.
      table = %{
        "group" => Enum.reverse(@groups),
        "value" => Enum.reverse(@values),
        "side" => Enum.reverse(@sides)
      }

      places =
        table
        |> layer(%{x: :group, y: :value, color: :side}, dodge_width: 0.8)
        |> DataFrame.pull(:x)

      # The two rows at 3 and at 4 in b trade turns with their order; every other row keeps its own.
      assert_places(
        places |> Enum.reverse() |> Enum.take(12),
        [dodge_width: 0.8] |> sides() |> Enum.take(12)
      )
    end

    test "leaves the only group at a position in the middle" do
      # Golden: u once and v once at a, v twice at b, dodge.width = .8.
      places =
        %{
          "group" => ["a", "a", "b", "b"],
          "value" => [1, 2, 3, 4],
          "side" => ["u", "v", "v", "v"]
        }
        |> layer(%{x: :group, y: :value, color: :side}, dodge_width: 0.8)
        |> DataFrame.pull(:x)

      assert_places(places, [0.8, 1.2, 2, 1.92], @rounded)
    end

    test "leaves the points at a position together where every group is a single point" do
      # Golden: u, v and w once each at a, dodge.width = .8.
      places =
        %{"group" => ["a", "a", "a"], "value" => [1, 2, 3], "side" => ["u", "v", "w"]}
        |> layer(%{x: :group, y: :value, color: :side}, dodge_width: 0.8)
        |> DataFrame.pull(:x)

      assert_places(places, across(["a", "a", "a"], [1, 2, 3]))
    end

    test "counts a missing value towards its group's points" do
      # Golden: u twice, once with no value, and v once, dodge.width = .8.
      places =
        %{"group" => ["a", "a", "a"], "value" => [nil, 1, 2], "side" => ["u", "u", "v"]}
        |> layer(%{x: :group, y: :value, color: :side}, dodge_width: 0.8)
        |> DataFrame.pull(:x)

      assert_places(Enum.take(places, -2), [0.8, 1.2])
    end

    test "gives no room to a group with no values" do
      # Golden: a group whose one value is missing beside one of two values.
      places =
        %{"group" => ["a", "a", "a"], "value" => [nil, 1, 2], "side" => ["u", "v", "v"]}
        |> layer(%{x: :group, y: :value, color: :side}, dodge_width: 0.8)
        |> DataFrame.pull(:x)

      assert_places(Enum.take(places, -2), [1, 0.8], @rounded)
    end
  end

  test "varwidth narrows a smaller group by the square root of its share of the largest" do
    # Golden: vipor 0.4.7's `offsetX(varwidth = TRUE, adjust = .5)`; ggbeeswarm's own argument
    # changes nothing (the module's opening comment).
    varied = across(@groups, @values, varwidth: true)
    plain = across(@groups, @values)

    assert Enum.take(varied, 12) == Enum.take(plain, 12)

    assert_places(Enum.drop(varied, 12), [
      1.913093933624409,
      2,
      1.884537010844441,
      2.0587572290262544
    ])
  end

  test "varwidth compares every group in the layer, across its panels" do
    # Two values in one panel and eight in the other: the smaller group spreads half as far.
    places =
      %{
        "group" => List.duplicate("a", 10),
        "value" => List.duplicate(7, 10),
        "panel" => ["p", "p"] ++ List.duplicate("q", 8)
      }
      |> Plot.new(%{x: :group, y: :value})
      |> Plot.layer(position: {Quasirandom, varwidth: true})
      |> Plot.facet_wrap(:panel)
      |> Giggly.layer_data()
      |> DataFrame.pull(:x)

    assert_places(Enum.take(places, 4), [1, 0.9, 1, 0.8])
  end

  describe "the axis moved across" do
    test "is y where y is the one discrete axis" do
      frame =
        layer(
          %{"group" => @groups, "value" => @values},
          %{x: :value, y: :group},
          []
        )

      assert_places(DataFrame.pull(frame, :y), across(@groups, @values))
      assert_places(DataFrame.pull(frame, :x), @values)
    end

    test "is x where both axes are discrete" do
      # Golden: a, a and b along x at u, v and u up y.
      frame =
        layer(
          %{"group" => ["a", "a", "b"], "value" => ["u", "v", "u"]},
          %{x: :group, y: :value},
          []
        )

      assert_places(DataFrame.pull(frame, :x), [1, 0.8, 2], @rounded)
      assert DataFrame.pull(frame, :y) == [1, 2, 1]
    end

    test "is the one orientation names over what the axes say" do
      # Golden: the values along x and the groups up y, orientation = "x", each value alone.
      frame =
        layer(%{"group" => ["a", "a", "b"], "value" => [1, 2, 5]}, %{x: :value, y: :group},
          orientation: :x
        )

      assert DataFrame.pull(frame, :x) == [1.0, 2.0, 5.0]
      assert DataFrame.pull(frame, :y) == [1, 1, 2]
    end

    test "is y over two continuous axes where orientation says so" do
      # Golden: values along x at places 1 and 2 up y, orientation = "y".
      frame =
        layer(
          %{"place" => [1, 1, 1, 2, 2, 2], "value" => [1, 2, 3, 1, 5, 6]},
          %{
            x: :value,
            y: :place
          },
          orientation: :y
        )

      [first, second, third | _rest] = DataFrame.pull(frame, :y)
      assert first == 1.0
      assert_in_delta second, 0.8, 1.0e-5
      assert_in_delta third, 1.19979, 1.0e-5
    end
  end

  test "leaves a point with a missing or infinite value where it is, and out of the density" do
    # Compared with the same points without it.
    [first, missing, second, infinite, third] =
      across(List.duplicate("a", 5), [3, nil, 4, :infinity, 5])

    assert {missing, infinite} == {1.0, 1.0}

    assert [first, second, third] == across(List.duplicate("a", 3), [3, 4, 5])
  end

  test "leaves the points of a layer with no values where they are" do
    assert across(["a", "b"], [nil, nil]) == [1.0, 2.0]
  end

  test "refuses a layer with no y, saying what it needs it for" do
    error =
      assert_raise ArgumentError, fn ->
        %{"value" => [1, 2]}
        |> Plot.new(%{x: :value})
        |> Plot.geom_rug(position: Quasirandom)
        |> Giggly.layer_data()
      end

    assert error.message =~ ":y"
  end

  describe "the pseudorandom method" do
    @many Enum.map(1..200, fn index -> :math.sin(index) * index / 50 end)

    defp random(options),
      do: across(List.duplicate("a", 200), @many, [method: :pseudorandom] ++ options)

    test "places each point within the density, on both sides of the middle" do
      # Its method is random, as ggbeeswarm's is, so only what must hold is asserted: no point goes
      # further than its share of the greatest density, and some go nearly that far each way.
      reaches = Density.shares(@many, 0.5, 1024)

      moves = Enum.map(random(width: 1), fn place -> place - 1 end)

      shares = Enum.zip_with(moves, reaches, fn move, reach -> move / reach end)

      assert Enum.all?(shares, fn share -> abs(share) <= 1 end)
      assert Enum.min(shares) < -0.9
      assert Enum.max(shares) > 0.9
    end

    test "draws the same places for the same seed and others for another" do
      assert random(seed: 3) == random(seed: 3)
      refute random(seed: 3) == random(seed: 4)
    end

    test "draws from seed 0 unless told otherwise" do
      assert random([]) == random(seed: 0)
    end

    test "draws in the table's order, however the groups are set" do
      # Dodged by next to nothing or not at all, a point draws the same turn, so it goes the same way.
      table = %{
        "group" => ["b", "a", "b", "a", "b", "a", "b", "a"],
        "value" => [1, 2, 3, 4, 5, 6, 7, 8],
        "side" => ["v", "v", "u", "u", "v", "v", "u", "u"]
      }

      ways = fn options ->
        table
        |> layer(%{x: :group, y: :value, color: :side}, [method: :pseudorandom] ++ options)
        |> DataFrame.pull(:x)
        |> Enum.zip_with(table["group"], fn place, group ->
          place > if(group == "a", do: 1, else: 2)
        end)
      end

      assert ways.(dodge_width: 1.0e-9) == ways.([])
      assert Enum.sort(Enum.uniq(ways.([]))) == [false, true]
    end

    test "draws each panel's points afresh, whatever other panels hold" do
      places =
        %{
          "group" => List.duplicate("a", 6),
          "value" => [1, 2, 4, 1, 2, 4],
          "panel" => ["p", "q", "q", "q", "p", "p"]
        }
        |> Plot.new(%{x: :group, y: :value})
        |> Plot.layer(position: {Quasirandom, method: :pseudorandom})
        |> Plot.facet_wrap(:panel)
        |> Giggly.layer_data()
        |> DataFrame.pull(:x)

      [first, _second, _third, _fourth, fifth, sixth] = places

      assert_places(
        [first, fifth, sixth],
        across(["a", "a", "a"], [1, 2, 4], method: :pseudorandom)
      )
    end

    test "leaves a lone point in the middle" do
      assert across(["a", "b"], [3, 4], method: :pseudorandom) == [1.0, 2.0]
    end
  end

  test "refuses an option it cannot place points by, naming the value" do
    for {option, value} <- [
          width: -1,
          width: "wide",
          dodge_width: -0.5,
          bandwidth: 0,
          bandwidth: :nrd0,
          bins: 1,
          bins: 2.5,
          method: :tukey,
          orientation: :z,
          seed: 1.5
        ] do
      error =
        assert_raise NimbleOptions.ValidationError, fn ->
          across(["a"], [1], [{option, value}])
        end

      assert error.message =~ inspect(value)
    end
  end

  test "takes the least each option allows" do
    assert across(["a", "a"], [1, 2], width: 0) == [1.0, 1.0]
    assert_places(across(["a", "a"], [1, 2], dodge_width: 0), [1, 0.8], @rounded)
    assert_places(across(["a", "a"], [7, 7], bins: 2), [1, 0.8])
  end
end
