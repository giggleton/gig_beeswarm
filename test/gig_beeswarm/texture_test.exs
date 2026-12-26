defmodule GigBeeswarm.TextureTest do
  use ExUnit.Case, async: true

  alias GigBeeswarm.Texture

  # What each draw gives is random, so what must hold of every one is tested, and is seen to hold of
  # vipor 0.4.7's own.

  # Golden: the 50 places vipor's `tukeyTexture(1:50, jitter = FALSE)` gave from one seed, in the
  # image `giggly-r:ggplot2-4.0.3-ggbeeswarm`.
  @vipor [
    5,
    77,
    33,
    85,
    49,
    97,
    37,
    69,
    1,
    41,
    25,
    73,
    13,
    89,
    53,
    93,
    29,
    61,
    9,
    45,
    21,
    65,
    17,
    81,
    57,
    99,
    15,
    63,
    31,
    51,
    19,
    91,
    47,
    79,
    27,
    55,
    95,
    3,
    67,
    35,
    83,
    23,
    75,
    11,
    43,
    7,
    71,
    59,
    87,
    39
  ]

  defp stream(seed), do: :rand.seed_s(:exsss, seed)

  defp patterns do
    ours =
      Enum.map(1..40, fn seed ->
        {places, _stream} = Texture.pattern(stream(seed))
        places
      end)

    [@vipor | ours]
  end

  # Which of the five parts of the width each place is in, and which of the part's five it is.
  defp steps(places) do
    places
    |> Enum.with_index()
    |> Enum.map(fn {place, index} ->
      start = if index < 25, do: 1, else: 3
      {div(place - start, 20), div(rem(place - start, 20), 4)}
    end)
  end

  defp assert_string(string) do
    runs = Enum.chunk_every(string, 5)
    assert Enum.all?(runs, fn run -> Enum.sort(run) == [0, 1, 2, 3, 4] end)
    assert Enum.all?(runs, fn run -> turns_back?(run) end)

    runs
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.each(fn [run, next] -> assert turns_back?(Enum.take(run, -2) ++ [hd(next)]) end)
  end

  defp turns_back?(string) do
    string
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.all?(fn [first, second, third] -> (second - first) * (third - second) < 0 end)
  end

  describe "the pattern" do
    test "takes 25 places once each, then the 25 between them" do
      for places <- patterns() do
        {first, second} = Enum.split(places, 25)
        assert Enum.sort(first) == Enum.to_list(1..97//4)
        assert Enum.sort(second) == Enum.to_list(3..99//4)
      end
    end

    test "crosses the width's five parts in runs, turning back at every step and between runs" do
      for places <- patterns() do
        places
        |> steps()
        |> Enum.map(fn {part, _step} -> part end)
        |> assert_string()
      end
    end

    test "crosses each part's own five places alike, by a string of its own" do
      for places <- patterns() do
        strings =
          places
          |> steps()
          |> Enum.group_by(fn {part, _step} -> part end, fn {_part, step} -> step end)
          |> Map.values()

        Enum.each(strings, fn string -> assert_string(string) end)
        assert length(Enum.uniq(strings)) > 1
      end
    end

    test "begins with any of the 32 runs that turn back at every step" do
      begun =
        for seed <- 1..400, uniq: true do
          {places, _stream} = Texture.pattern(stream(seed))

          places
          |> steps()
          |> Enum.take(5)
          |> Enum.map(fn {part, _step} -> part end)
        end

      assert length(begun) == 32
    end
  end

  describe "the turns" do
    defp turns(values, isolated \\ :kept, seed \\ 1) do
      {turns, _stream} = Texture.turns(values, isolated, stream(seed))
      turns
    end

    test "go through the pattern again after 50 values, each nudged within a place's room" do
      {places, _stream} = Texture.pattern(stream(1))

      nudges =
        1..120
        |> Enum.to_list()
        |> turns()
        |> Enum.zip_with(Stream.cycle(places), fn turn, place -> 50 * (turn + 1) - place end)

      assert Enum.all?(nudges, fn nudge -> abs(nudge) <= 1.000001 end)
      assert Enum.min(nudges) < -0.9
      assert Enum.max(nudges) > 0.9
      assert length(Enum.uniq(nudges)) == 120
    end

    test "are taken in order of value, equal ones in the order given" do
      # Golden: which of six turns vipor gave each of 2, 1, 2, 1, 2, 1.
      in_order = turns([1, 2, 3, 4, 5, 6])

      assert turns([2, 1, 2.0, 1, 2, 1.0]) ==
               Enum.map([3, 0, 4, 1, 5, 2], fn rank -> Enum.at(in_order, rank) end)
    end

    test "are the middle for a value with none near it either side, where those are centred" do
      # Golden: vipor's `offsetSingleGroup(method = "tukey")` left both of the last two in the
      # middle 0.304 apart, and neither at 0.302, 0.303 being 0.03 of the interquartile range.
      crowd = Enum.map(0..200, fn index -> index / 10 end)

      for {apart, middle} <- [{0.302, false}, {0.304, true}] do
        values = Enum.concat(crowd, [50, 50 + apart])
        turns = turns(values, :centred)

        assert Enum.map(Enum.take(turns, -2), fn turn -> turn == 0 end) == [middle, middle]
        assert Enum.take(turns, 201) == Enum.take(turns(values), 201)
        refute 0.0 in turns(values)
      end
    end

    test "go on from the stream given, and leave it where they stop" do
      {_turns, left} = Texture.turns([1, 2], :kept, stream(1))
      refute left == stream(1)
      refute turns([1, 2, 3]) == turns([1, 2, 3], :kept, 2)
    end
  end
end
