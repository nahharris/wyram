defmodule Wyram.Poses.Sides do
  @moduledoc false

  @middle [:root, :hips, :torso, :head]

  # Defines the pose `right` and its mirror image `left`.
  defmacro defsides(right, left, do: body) do
    {pose, _} = Code.eval_quoted(body)
    frames = for {at, joints} <- pose.frames, do: {at, mirror(joints)}
    mirrored = seen(%{pose | frames: frames})

    quote do
      defpose(unquote(right), do: unquote(body))
      defpose(unquote(left), do: unquote(Macro.escape(mirrored)))
    end
  end

  defp seen(%{own_view: view} = pose),
    do: %{pose | own_view: %{view | parts: Enum.map(view.parts, &other(Atom.to_string(&1)))}}

  defp seen(pose), do: pose

  @doc "The same joints on the other side of the body."
  def mirror(joints), do: Map.new(joints, fn {role, angles} -> joint(role, angles) end)

  # `out` and `turn` of a limb already count from its own side.
  defp joint(role, {forward, out}) when role in @middle, do: {role, {forward, -out}}
  defp joint(role, {forward, out, turn}) when role in @middle, do: {role, {forward, -out, -turn}}
  defp joint(role, angles), do: {other(Atom.to_string(role)), angles}

  defp other("left_" <> part), do: String.to_existing_atom("right_" <> part)
  defp other("right_" <> part), do: String.to_existing_atom("left_" <> part)
  defp other(role), do: String.to_existing_atom(role)
end
