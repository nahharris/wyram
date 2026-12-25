defmodule Wyram.Engine.Stacks.Flame do
  @moduledoc false
  @width 1200
  @line 20

  def svg(engine, native) do
    {top, height} = chart("Engine", engine, 0, "#B9E4FF")
    {bottom, total} = chart("Native", native, height, "#FFCB98")

    [
      ~s(<svg xmlns="http://www.w3.org/2000/svg" width="#{@width}" height="#{total}" font-family="monospace" font-size="12">),
      top,
      bottom,
      "</svg>"
    ]
  end

  defp chart(label, side, y, color) do
    data = side |> Jason.encode!() |> Jason.decode!()

    stacks =
      for stack <- data["stacks"] || [],
          do: {stack["count"], Enum.map(stack["frames"], &(&1["symbol"] || "unknown"))}

    depth = Enum.max([1 | Enum.map(stacks, fn {_, frames} -> length(frames) end)])
    base = y + 20 + depth * @line
    count = data["samples"]
    title = if count, do: "#{count} samples", else: "unavailable"

    {[
       ~s(<text x="4" y="#{y + 15}">#{label}: #{title}</text>),
       bars(stacks, 0, base - @line, @width / max(count || 1, 1), color)
     ], base + 10}
  end

  defp bars(stacks, x, y, scale, color) do
    groups =
      for {n, [head | tail]} <- stacks, reduce: %{} do
        acc -> Map.update(acc, head, [{n, tail}], &[{n, tail} | &1])
      end

    {drawing, _} =
      Enum.map_reduce(Enum.sort(groups), x, fn {name, group}, left ->
        total = Enum.sum_by(group, &elem(&1, 0))
        width = scale * total
        label = name |> String.slice(0, max(0, trunc((width - 6) / 8))) |> escape()

        block = [
          ~s(<g><title>#{escape(name)} — #{total}</title>),
          ~s(<rect x="#{left}" y="#{y}" width="#{width}" height="19" fill="#{color}" stroke="white"/>),
          ~s(<text x="#{left + 3}" y="#{y + 14}">#{label}</text></g>),
          bars(group, left, y - @line, scale, color)
        ]

        {block, left + width}
      end)

    drawing
  end

  defp escape(s),
    do:
      s
      |> String.replace("&", "&amp;")
      |> String.replace("<", "&lt;")
      |> String.replace(">", "&gt;")
end
