defmodule GigBeeswarmTest do
  use ExUnit.Case, async: true

  alias Giggly.{DataFrame, Plot}

  doctest GigBeeswarm

  defp plot do
    Plot.new(%{"group" => ["a", "a", "b"], "value" => [1, 1, 3]}, %{x: :group, y: :value})
  end

  describe "geom_quasirandom/3" do
    test "draws points where its position puts them, in the looks a point takes" do
      frame =
        plot()
        |> GigBeeswarm.geom_quasirandom(%{color: :group}, width: 0.2, size: 3)
        |> Giggly.layer_data()

      assert DataFrame.pull(frame, :x) == [1.0, 0.9, 2.0]
      assert DataFrame.pull(frame, :size) == [3, 3, 3]
      assert Enum.uniq(DataFrame.pull(frame, :color)) == ["#F8766D", "#00BFC4"]
    end

    test "takes every option of a point it says it does" do
      frame =
        plot()
        |> GigBeeswarm.geom_quasirandom(stroke: 2, shape: 21, fill: "red", alpha: 0.5)
        |> Giggly.layer_data()

      assert DataFrame.pull(frame, :stroke) == [2, 2, 2]
    end

    test "takes its options in the mapping's place" do
      frame =
        plot()
        |> GigBeeswarm.geom_quasirandom(width: 0.2)
        |> Giggly.layer_data()

      assert DataFrame.pull(frame, :x) == [1.0, 0.9, 2.0]
    end

    test "refuses a position, naming its own" do
      error =
        assert_raise ArgumentError, fn ->
          GigBeeswarm.geom_quasirandom(plot(), position: :jitter)
        end

      assert error.message =~ "GigBeeswarm.Quasirandom"
    end

    test "refuses an option points do not take, naming it" do
      error =
        assert_raise NimbleOptions.ValidationError, fn ->
          GigBeeswarm.geom_quasirandom(plot(), linetype: :dashed)
        end

      assert error.message =~ "linetype"
    end
  end

  describe "geom_beeswarm/3" do
    test "leaves its points where their values are until they are drawn, in the looks a point takes" do
      frame =
        plot()
        |> GigBeeswarm.geom_beeswarm(%{color: :group}, size: 3, stroke: 2, spacing: 2)
        |> Giggly.layer_data()

      assert DataFrame.pull(frame, :x) == [1, 1, 2]
      assert DataFrame.pull(frame, :size) == [3, 3, 3]
      assert DataFrame.pull(frame, :stroke) == [2, 2, 2]
      assert Enum.uniq(DataFrame.pull(frame, :color)) == ["#F8766D", "#00BFC4"]
    end

    test "names itself where a look points do not take is refused" do
      error =
        assert_raise ArgumentError, fn ->
          GigBeeswarm.geom_beeswarm(plot(), linetype: :dashed)
        end

      assert error.message =~ "GigBeeswarm.geom_beeswarm/3"
      assert error.message =~ "linetype"
    end
  end
end
