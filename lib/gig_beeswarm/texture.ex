defmodule GigBeeswarm.Texture do
  @moduledoc false

  # The turns of a textured dot strip, Tukey and Tukey's, as vipor's manual describes them and its
  # output shows: at random, but so that near values stand well apart and every part of the width is
  # used alike. The paper (1990) could not be had, so what the manual leaves out is vipor 0.4.7's as
  # it was seen to run.
  #
  # The width is cut into five parts, and each part into five places. Points in order of value take
  # the parts by a string of runs, each run the five parts in an order that turns back at every step,
  # and each run's first turning back from the last step of the run before. The points in a part take
  # its places by a string of the part's own, made alike, so the first 25 points take 25 different
  # places. The next 25 take the places half way between, the pattern begins again after 50, and
  # each point is nudged by up to half the space between one of the 50 places and the next.

  alias GigBeeswarm.Density

  @cuts 5
  @pattern_runs 10
  @pattern_points @cuts * @pattern_runs
  @block_points @cuts * @cuts

  # The width in the units the places are laid out in: 25 places 4 apart from 1, or from 3.
  @width 100
  @apart 4

  # A value further than this share of the interquartile range from both its neighbours is isolated.
  @isolated_share 0.03

  # The orders of the five in which no two steps running go the same way, 32 of them.
  @runs (for first <- 0..4,
             second <- 0..4,
             third <- 0..4,
             fourth <- 0..4,
             fifth <- 0..4,
             run = [first, second, third, fourth, fifth],
             Enum.uniq(run) == run,
             (second - first) * (third - second) < 0,
             (third - second) * (fourth - third) < 0,
             (fourth - third) * (fifth - fourth) < 0 do
           run
         end)

  # Each value's turn, from -1 to 1, in the values' order, equal ones ranked as they come, and the
  # stream the draws leave. Isolated values are `:kept` where they fall or `:centred`.
  @doc false
  @spec turns([number(), ...], :kept | :centred, :rand.state()) :: {[float()], :rand.state()}
  def turns([_first, _second | _rest] = values, isolated, stream) do
    ordered =
      values
      |> Enum.with_index()
      |> Enum.sort()

    {places, stream} = pattern(stream)

    {turns, stream} =
      places
      |> Stream.cycle()
      |> Enum.take(length(values))
      |> Enum.map_reduce(stream, fn place, stream ->
        {draw, stream} = :rand.uniform_s(stream)
        {(place + 2 * draw - 1) / (@width / 2) - 1, stream}
      end)

    turns =
      ordered
      |> Enum.map(fn {value, _index} -> value end)
      |> isolated(isolated, values)
      |> Enum.zip_with(turns, fn isolated?, turn -> if isolated?, do: 0.0, else: turn end)
      |> Enum.zip_with(ordered, fn turn, {_value, index} -> {index, turn} end)
      |> Enum.sort()
      |> Enum.map(fn {_index, turn} -> turn end)

    {turns, stream}
  end

  # The 50 places the pattern goes through, in order.
  @doc false
  @spec pattern(:rand.state()) :: {[pos_integer()], :rand.state()}
  def pattern(stream) do
    {parts, stream} = string(@pattern_runs, stream)

    {within, stream} =
      Enum.map_reduce(1..@cuts, stream, fn _part, stream ->
        string(div(@pattern_points, @cuts * @cuts), stream)
      end)

    {places, _left} =
      parts
      |> Enum.with_index()
      |> Enum.map_reduce(Map.new(Enum.with_index(within, fn own, part -> {part, own} end)), fn
        {part, index}, left ->
          {step, left} = Map.get_and_update!(left, part, fn [step | rest] -> {step, rest} end)
          {@apart * (@cuts * part + step) + start(index), left}
      end)

    {places, stream}
  end

  defp start(index) when index < @block_points, do: 1
  defp start(_index), do: 1 + div(@apart, 2)

  # So many runs one after another, each drawn evenly from those that turn back from the last.
  defp string(runs, stream) do
    {string, {_last, stream}} =
      Enum.flat_map_reduce(1..runs, {:none, stream}, fn _run, {last, stream} ->
        fitting = Enum.filter(@runs, fn run -> turns_back?(last, run) end)
        {draw, stream} = :rand.uniform_s(length(fitting), stream)
        run = Enum.at(fitting, draw - 1)
        {run, {Enum.take(run, -2), stream}}
      end)

    {string, stream}
  end

  defp turns_back?(:none, _run), do: true
  defp turns_back?([before, last], [first | _rest]), do: (last - before) * (first - last) < 0

  # Whether each value, in order, is one to be centred.
  defp isolated(ordered, :kept, _values), do: Enum.map(ordered, fn _value -> false end)

  defp isolated(ordered, :centred, values) do
    reach = @isolated_share * Density.interquartile_range(values)

    far =
      ordered
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [value, next] -> next - value > reach end)

    Enum.zip_with([true | far], Enum.concat(far, [true]), fn below, above -> below and above end)
  end
end
