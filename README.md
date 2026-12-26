# GigBeeswarm

Points for [Giggly](https://github.com/giggleton/giggly) set side by side where they would lie on one
another, after R's ggbeeswarm: every value in a group shows, and the points together show the
group's shape.

## Installation

Not yet on Hex. Once it is, add it to your dependencies in `mix.exs`, beside Giggly:

```elixir
def deps do
  [
    {:giggly, "~> 0.5.0"},
    {:gig_beeswarm, "~> 0.1.0"}
  ]
end
```

## Use

`geom_quasirandom/3` adds a layer of points to a `Giggly.Plot`, drawn as Giggly's own `geom_point/3`
draws them and spread sideways within the density of their group's values:

```elixir
GigDatasets.mpg()
|> Giggly.Plot.new(%{x: :class, y: :hwy})
|> GigBeeswarm.geom_quasirandom()
|> Giggly.to_svg()
```

It takes Giggly's options for points, and the spreading's:

- `method:`, `:quasirandom`, which spreads the points evenly and draws the same plot every time, or
  `:pseudorandom`, which places them at random, the same for the same `seed:`;
- `width:`, how far a point may move, and `varwidth:`, whether smaller groups spread less;
- `bandwidth:` and `bins:`, how smooth the density is and how finely it is worked out;
- `dodge_width:`, which sets the groups at one position side by side, unless every group is a single
  point;
- `orientation:`, for groups set along a continuous axis.

The spreading is a position, `GigBeeswarm.Quasirandom`, so another layer can move the same way:

```elixir
Giggly.Plot.geom_text(plot, %{label: :model}, position: GigBeeswarm.Quasirandom)
```

The [changelog](CHANGELOG.md) says what each release changed.

## Relationship to ggbeeswarm

Checked against ggbeeswarm 0.7.3 on ggplot2 4.0.3: `geom_quasirandom/3` with the `:quasirandom` method
places every point where ggbeeswarm's does, to within round-off. Its code is not ported; the layout
is built from its documentation, and from running it.

Where it differs:

- `varwidth: true` narrows a smaller group by the square root of its size over the largest group's,
  as ggbeeswarm's manual describes; in ggbeeswarm 0.7.3 the argument changes nothing.
- `:pseudorandom` draws from `seed:`, 0 unless given, so a plot is drawn the same way every time;
  ggbeeswarm's differs from one drawing to the next.
- `bins:` is R's `nbins`, and `dodge_width:` its `dodge.width`.
