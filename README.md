# GigBeeswarm

Points for [Giggly](https://github.com/giggleton/giggly) set side by side where they would lie on one
another, after R's ggbeeswarm: every value in a group shows, and the points together show the
group's shape.

## Installation

Add it to your dependencies in `mix.exs`, beside Giggly:

```elixir
def deps do
  [
    {:giggly, "~> 0.5.0"},
    {:gig_beeswarm, "~> 0.1.0"}
  ]
end
```

In a Livebook notebook's setup cell, install `kino_giggly` with them, which draws the plot a cell
ends with; the examples below take their data from `gig_datasets`:

```elixir
Mix.install([
  {:giggly, "~> 0.5.0"},
  {:gig_beeswarm, "~> 0.1.0"},
  {:kino_giggly, "~> 0.4.0"},
  {:gig_datasets, "~> 0.2.0"}
])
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

- `method:`, `:quasirandom`, which spreads the points evenly and draws the same plot every time;
  `:pseudorandom`, which places them at random, the same for the same `seed:`; `:smiley` and
  `:frowney`, which set near values in bands, the highest of each at its ends or the lowest
  (`:maxout` and `:minout` are second names for them); or `:tukey` and `:tukey_dense`, a textured
  strip, at random but with near values well apart, as wide at every value or within the density;
- `width:`, how far a point may move, and `varwidth:`, whether smaller groups spread less;
- `bandwidth:` and `bins:`, how smooth the density is and how finely it is worked out, which for the
  bands is also how many there are;
- `dodge_width:`, which sets the groups at one position side by side, unless every group is a single
  point;
- `orientation:`, for groups set along a continuous axis.

The spreading is a position, `GigBeeswarm.Quasirandom`, so another layer can move the same way:

```elixir
Giggly.Plot.geom_text(plot, %{label: :model}, position: GigBeeswarm.Quasirandom)
```

`geom_beeswarm/3` packs the points side by side instead, each moved by just enough that none overlaps
another, at whatever size the plot is drawn:

```elixir
GigDatasets.mpg()
|> Giggly.Plot.new(%{x: :class, y: :hwy})
|> GigBeeswarm.geom_beeswarm(size: 1)
|> Giggly.to_svg()
```

It takes Giggly's options for points, and the packing's:

- `method:`, `:swarm`, which places the points one at a time, `:compact_swarm`, which makes a
  narrower swarm, or `:square`, `:hex` or `:center`, which set the points in rows on a grid;
- `preserve_data_axis:`, whether points on a grid stay at their own values rather than their rows';
- `spacing:`, how far apart the points are set, as a multiple of their size;
- `side:`, whether they go both ways from the middle, or only `:before` it or `:after` it;
- `priority:`, which points are placed first, and so lie nearest the middle;
- `corral:` and `corral_width:`, what becomes of points in a swarm wider than its space: a crowded
  one otherwise runs into its neighbours, and past the panel's edge, where it is cut off;
- `orientation:`, for groups set along a continuous axis, and `seed:`, for what is drawn at random.

Groups at one position are set side by side by Giggly's own `position: {:dodge, width: 0.8}`. Under
`coord_radial/2` the finished swarm is bent with the axes, so its points overlap or stand apart.

The [changelog](CHANGELOG.md) says what each release changed, and the notebook
[`notebooks/gig_beeswarm.livemd`](https://github.com/giggleton/gig_beeswarm/blob/main/notebooks/gig_beeswarm.livemd)
shows both layers and what their options do.

## Relationship to ggbeeswarm

Checked against ggbeeswarm 0.7.3 on ggplot2 4.0.3: `geom_quasirandom/3` places every point where
ggbeeswarm's does, to within round-off, by every method that draws nothing at random, and
`geom_beeswarm/3` packs circles as beeswarm 0.4.0, which ggbeeswarm packs with, does. Their code is
not ported; the layouts are built from their documentation, and from running them.

Where it differs:

- `varwidth: true` narrows a smaller group by the square root of its size over the largest group's,
  as ggbeeswarm's manual describes; in ggbeeswarm 0.7.3 the argument changes nothing.
- `:tukey` and `:tukey_dense` are Tukey and Tukey's textured dot strips (1990) as vipor 0.4.7, which
  ggbeeswarm draws on, makes them. The paper itself could not be found, so they are built from
  vipor's manual and its output.
- `:pseudorandom`, `:tukey` and `:tukey_dense` draw from `seed:`, 0 unless given, so a plot is drawn
  the same way every time; ggbeeswarm's differ from one drawing to the next.
- `geom_beeswarm/3` packs its points by their size as drawn, so they touch at `spacing: 1` whatever
  the plot's size, and points of different sizes each take their own room. ggbeeswarm packs them
  before the plot has a size, as though all were one size, and its `cex` is set by eye. Under
  `coord_radial()` both bend the packed swarm, so there neither's points just touch.
- A continuous axis is not widened for the points `geom_beeswarm/3` moves past its ends, as
  ggbeeswarm's is, since they are moved once the axes are set.
- `method: :compact_swarm` is R's `"compactswarm"`, and `:tukey_dense` its `"tukeyDense"`;
  `preserve_data_axis:` is its `preserve.data.axis`; `side:` is `:both`, `:after` and `:before` for
  its 0, 1 and -1; and dodging is Giggly's own, for its `dodge.width`.
- `bins:` is R's `nbins`, and `dodge_width:` its `dodge.width`.
