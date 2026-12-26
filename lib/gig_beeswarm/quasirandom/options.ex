defmodule GigBeeswarm.Quasirandom.Options do
  @moduledoc false

  # The options of `GigBeeswarm.Quasirandom`, apart from it so that its documentation can list them
  # as it compiles.

  @doc false
  @spec schema() :: keyword()
  def schema do
    [
      method: [
        type:
          {:in,
           [
             :quasirandom,
             :pseudorandom,
             :smiley,
             :frowney,
             :maxout,
             :minout,
             :tukey,
             :tukey_dense
           ]},
        default: :quasirandom,
        doc:
          "How the points are spread within the density: evenly, in turn (`:quasirandom`); at " <>
            "random (`:pseudorandom`); in bands of near values, each band's highest values " <>
            "outermost (`:smiley`, or `:maxout`) or its lowest (`:frowney`, or `:minout`); or as " <>
            "a textured strip, at random but evenly (`:tukey_dense`), or that and as wide at " <>
            "every value (`:tukey`)."
      ],
      width: [
        type: {:custom, __MODULE__, :validate_width, []},
        doc:
          "How far a point may move either way, in the units of the axis it moves across, a " <>
            "number of 0 or more; where none is given, 0.4 of the smallest space between two " <>
            "groups' middles in the panel, so a panel missing a group between two others spreads " <>
            "those wider. A width given is every panel's."
      ],
      bandwidth: [
        type: {:custom, __MODULE__, :validate_bandwidth, []},
        default: 0.5,
        doc:
          "How smooth the density is, as a multiple of the bandwidth Silverman's rule gives, a " <>
            "number above 0: the smaller, the closer the points follow each bump."
      ],
      bins: [
        type: {:custom, __MODULE__, :validate_bins, []},
        doc:
          "How many places the density is worked out at, a whole number of 2 or more. The methods " <>
            "that set points in bands cut them at these places, so more makes narrower bands of " <>
            "fewer points. Where none is given, 1024 for `:quasirandom` and `:pseudorandom`, and a " <>
            "fifth as many as the group's points for the others."
      ],
      varwidth: [
        type: :boolean,
        default: false,
        doc:
          "Whether a smaller group spreads less: by the square root of its number of points over " <>
            "the layer's largest group's."
      ],
      dodge_width: [
        type: {:custom, __MODULE__, :validate_width, []},
        doc:
          "How wide the space is that the groups at one position share, set side by side and each " <>
            "spread within its own density, a number of 0 or more; where none is given, or every " <>
            "group is a single point, the points at a position are spread together, whatever " <>
            "their group."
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
          "The seed `:pseudorandom`, `:tukey` and `:tukey_dense` draw from: the same seed draws " <>
            "the same plot."
      ]
    ]
  end

  @doc false
  @spec validate_width(term()) :: {:ok, number()} | {:error, String.t()}
  def validate_width(width) when is_number(width) and width >= 0, do: {:ok, width}

  def validate_width(other),
    do: {:error, "expected a number of 0 or more, got: #{inspect(other)}"}

  @doc false
  @spec validate_bandwidth(term()) :: {:ok, number()} | {:error, String.t()}
  def validate_bandwidth(bandwidth) when is_number(bandwidth) and bandwidth > 0,
    do: {:ok, bandwidth}

  def validate_bandwidth(other),
    do: {:error, "expected a number above 0, got: #{inspect(other)}"}

  @doc false
  @spec validate_bins(term()) :: {:ok, pos_integer()} | {:error, String.t()}
  def validate_bins(bins) when is_integer(bins) and bins >= 2, do: {:ok, bins}

  def validate_bins(other),
    do: {:error, "expected a whole number of 2 or more, got: #{inspect(other)}"}
end
