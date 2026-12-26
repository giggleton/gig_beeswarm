defmodule GigBeeswarm.Beeswarm do
  @moduledoc false

  # The geom `GigBeeswarm.geom_beeswarm/3` draws with: Giggly's points (`Giggly.Geom.Point`), those
  # at one position set side by side so that none overlaps another. Its options are documented
  # there.

  use Giggly.Geom

  # Its rows are set up, keyed and drawn as points', by delegation, each row's point on its own, and
  # the drawing (`GigBeeswarm.Swarm`) moves each once it knows the panel's size, since how far apart
  # points must lie turns on their size in points against the panel's. A point's size is the
  # circle's Giggly draws for its `size` and `stroke`, outline included, whatever its shape. A row
  # that draws no point takes no room, and one at an infinite place or value stays where it is.
  #
  # Under coordinates that bend the axes they are packed flat and the swarm bent
  # (`GigBeeswarm.Panel`).
  #
  # ggbeeswarm packs its points before the plot has a size, so there they meet at one size of plot
  # only, and are set apart by its `cex`; here `spacing:` 1 is points that touch, at any size.
  # Otherwise its places are followed: its order of placing, the side it takes where two are as
  # near, and what it does with a point outside its corral.

  alias GigBeeswarm.{Axes, Panel, Swarm}
  alias Giggly.{DataFrame, Geom}

  @enforce_keys [
    :method,
    :spacing,
    :side,
    :priority,
    :corral,
    :corral_width,
    :preserve_data_axis,
    :orientation,
    :seed
  ]
  defstruct @enforce_keys

  @opaque t :: %__MODULE__{
            method: :swarm | :compact_swarm | :square | :hex | :center,
            spacing: number(),
            side: :both | :before | :after,
            priority: :ascending | :descending | :density | :random | :none,
            corral: :none | :gutter | :wrap | :random | :omit,
            corral_width: number(),
            preserve_data_axis: boolean(),
            orientation: :none | :x | :y,
            seed: integer()
          }

  # Font points and line-width units (1/96 inch) in a millimetre, and points in a line-width unit,
  # as Giggly takes a point's size and stroke.
  @font_points 72.27 / 25.4
  @line_width_units 96 / 25.4
  @line_width_unit 72 / 96

  # How wide a circle is against its font size.
  @circle_share 0.75

  @impl Giggly.Geom
  def options do
    [
      method: [
        type: {:in, [:swarm, :compact_swarm, :square, :hex, :center]},
        default: :swarm,
        doc:
          "How the points are placed: one at a time in `priority:`'s order, each as near the " <>
            "middle as those before it leave room (`:swarm`); next whichever can sit nearest the " <>
            "middle (`:compact_swarm`), which makes a narrower swarm; or in rows, each point's " <>
            "value moved to its row's: on a square grid (`:square`), on one whose rows are each " <>
            "set evenly round the middle (`:center`), or with each row half a point along from " <>
            "the next (`:hex`), which packs them closest."
      ],
      spacing: [
        type: {:custom, __MODULE__, :validate_above_zero, []},
        default: 1,
        doc:
          "How far apart the points are set, as a multiple of their size, a number above 0: at 1 " <>
            "neighbours touch, above it they stand apart, and below it they overlap."
      ],
      side: [
        type: {:in, [:both, :before, :after]},
        default: :both,
        doc:
          "Which way points move from the middle: `:both`, `:after`, toward higher positions " <>
            "(right, or up where the values run across), or `:before`, toward lower ones."
      ],
      priority: [
        type: {:in, [:ascending, :descending, :density, :random, :none]},
        default: :ascending,
        doc:
          "Which points are placed first, and so lie nearest the middle: the lowest values, the " <>
            "highest (`:descending`), those where values lie closest together (`:density`), any " <>
            "(`:random`), or the table's first rows (`:none`). A `:compact_swarm` goes by it only " <>
            "between points that can sit equally near, and `:square`, `:hex` and `:center` " <>
            "never do: their rows fill in the table's order."
      ],
      corral: [
        type: {:in, [:none, :gutter, :wrap, :random, :omit]},
        default: :none,
        doc:
          "What becomes of points that would lie outside `corral_width:`: they lie there " <>
            "(`:none`), are gathered at its edge (`:gutter`), carry on from its other edge " <>
            "(`:wrap`), are put anywhere within it (`:random`), or are left out (`:omit`). All but " <>
            "`:none` and `:omit` let points overlap."
      ],
      corral_width: [
        type: {:custom, __MODULE__, :validate_above_zero, []},
        default: 0.9,
        doc:
          "How wide the space is that `corral:` keeps a swarm to, in the units of the axis the " <>
            "points move across, a number above 0: round the middle, or from it where `side:` is " <>
            "one side."
      ],
      preserve_data_axis: [
        type: :boolean,
        default: false,
        doc:
          "Whether `:square`, `:hex` and `:center` leave each point at its own value, moving it " <>
            "only sideways, so that points of neighbouring rows may overlap. The other methods " <>
            "never move a value."
      ],
      orientation: [
        type: {:in, [:x, :y]},
        doc:
          "The axis the groups are set along: `:x`, their values running up, or `:y`, running " <>
            "across; where none is given, `:y` where y is the one discrete axis, else `:x`."
      ],
      seed: [
        type: :integer,
        default: 0,
        doc:
          "The seed that `priority: :random` and `corral: :random` draw from: the same seed draws " <>
            "the same plot."
      ]
    ]
  end

  @doc false
  @spec validate_above_zero(term()) :: {:ok, number()} | {:error, String.t()}
  def validate_above_zero(number) when is_number(number) and number > 0, do: {:ok, number}

  def validate_above_zero(other),
    do: {:error, "expected a number above 0, got: #{inspect(other)}"}

  @impl Giggly.Geom
  def new(options) do
    struct!(__MODULE__, Keyword.merge([orientation: :none], Keyword.take(options, @enforce_keys)))
  end

  # A point's stroke is named beside what Giggly's points list, which leave out what no scale maps:
  # a layer may set only what its geom names.
  @impl Giggly.Geom
  def accepted_aesthetics(_geom), do: [:stroke | Geom.Point.accepted_aesthetics(point())]

  @impl Giggly.Geom
  def required_aesthetics(_geom), do: Geom.Point.required_aesthetics(point())

  @impl Giggly.Geom
  def default_aesthetics(_geom, element), do: Geom.default_aesthetics(point(), element)

  # Which way the layer runs is written where Giggly's positions look for it, so that dodging moves
  # points along the axis their swarms are set along. The layer's lowest and highest values are
  # written too, since a grid's rows start from them in every panel, and a panel's rows alone do not
  # say what the others hold.
  @impl Giggly.Geom
  def setup_data(geom, frame, axis_types) do
    {across, along} = Axes.across_and_along(geom.orientation, axis_types)
    count = DataFrame.row_count(frame)

    {lowest, highest} =
      frame
      |> DataFrame.pull(along)
      |> Enum.filter(fn value -> is_number(value) end)
      |> Enum.min_max(fn -> {nil, nil} end)

    point()
    |> Geom.setup_data(frame, axis_types)
    |> DataFrame.put(:flipped_aes, List.duplicate(across == :y, count))
    |> DataFrame.put(:lowest_value, List.duplicate(lowest, count))
    |> DataFrame.put(:highest_value, List.duplicate(highest, count))
  end

  # Giggly 0.5.0 draws a layer only in the panels that hold a row of it, but does not promise to.
  @impl Giggly.Geom
  def draw_panel(geom, frame, context) do
    case DataFrame.row_count(frame) do
      0 -> []
      count -> [swarm(geom, DataFrame.put(frame, :row, Enum.to_list(0..(count - 1))), context)]
    end
  end

  @impl Giggly.Geom
  def draw_key(_geom, key, context), do: Geom.draw_key(point(), key, context)

  @impl Giggly.Geom
  def key_size(_geom, key, context), do: Geom.key_size(point(), key, context)

  defp point, do: Geom.new(Geom.Point, [])

  defp swarm(geom, frame, context) do
    {across, along} = if hd(DataFrame.pull(frame, :flipped_aes)), do: {:y, :x}, else: {:x, :y}
    panel = Panel.new(context, across, along)
    rows = DataFrame.split(frame, :row)

    points =
      [
        DataFrame.pull(frame, :row),
        DataFrame.pull(frame, across),
        DataFrame.pull(frame, along),
        DataFrame.pull(frame, :size),
        DataFrame.pull(frame, :stroke),
        Panel.places(panel, frame),
        edges(geom, frame, panel),
        ends(frame, panel)
      ]
      |> Enum.zip_with(fn [row, middle, value, size, stroke, place, edges, ends] ->
        %{
          middle: middle,
          value: value,
          place: place,
          edges: edges,
          ends: ends,
          diameter: diameter(size, stroke),
          primitives: Geom.draw_panel(point(), Map.fetch!(rows, row), context)
        }
      end)
      |> Enum.reject(fn drawn -> drawn.primitives == [] end)

    settings =
      Map.take(geom, [:method, :spacing, :side, :priority, :corral, :preserve_data_axis, :seed])

    %Swarm{points: points, panel: panel, settings: settings}
  end

  # The circle a point of this size is drawn as, its outline's width added, in points.
  defp diameter(size, stroke) when is_number(size) and is_number(stroke) do
    outline = stroke * @line_width_units / 2
    @circle_share * (size * @font_points + outline) + outline * @line_width_unit
  end

  defp diameter(size, _no_stroke) when is_number(size), do: @circle_share * size * @font_points
  defp diameter(_no_size, _stroke), do: 0.0

  # Where each row's corral starts and ends in the panel, level with the row.
  defp edges(geom, frame, panel) do
    {low, high} =
      case geom.side do
        :both -> {-geom.corral_width / 2, geom.corral_width / 2}
        :after -> {0, geom.corral_width}
        :before -> {-geom.corral_width, 0}
      end

    Enum.zip(
      Panel.places(panel, shifted(frame, panel.across, low)),
      Panel.places(panel, shifted(frame, panel.across, high))
    )
  end

  # Where each row would lie at its layer's lowest value and at its highest.
  defp ends(frame, panel) do
    [lowest, highest] =
      Enum.map([:lowest_value, :highest_value], fn name ->
        Panel.places(panel, DataFrame.put(frame, panel.along, DataFrame.pull(frame, name)))
      end)

    Enum.zip(lowest, highest)
  end

  defp shifted(frame, across, shift) do
    moved =
      frame
      |> DataFrame.pull(across)
      |> Enum.map(fn place -> if is_number(place), do: place + shift / 1, else: place end)

    DataFrame.put(frame, across, moved)
  end
end
