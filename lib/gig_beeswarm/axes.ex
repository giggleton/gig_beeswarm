defmodule GigBeeswarm.Axes do
  @moduledoc false

  # Which axis points are moved across and which their values lie along, as every layer here takes
  # them: values up unless `orientation` says otherwise or, where it is `:none`, y is the one
  # discrete axis.

  @doc false
  @spec across_and_along(:none | :x | :y, Giggly.Position.axis_types()) :: {:x, :y} | {:y, :x}
  def across_and_along(:x, _axis_types), do: {:x, :y}
  def across_and_along(:y, _axis_types), do: {:y, :x}

  def across_and_along(:none, %{x: x, y: :discrete}) when x != :discrete, do: {:y, :x}
  def across_and_along(:none, _axis_types), do: {:x, :y}
end
