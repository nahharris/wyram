defmodule Wyram.Name do
  @moduledoc """
  What a player reads for something that a plugin declares.

  A declaration can set `name`. Without one it is made of the ID: `"forest:tall_fern"` is Tall Fern. IDs are what
  saves, tabs and references use, so a name can change at any time.
  """
  @longest 48

  @doc "The name of an ID that has none of its own."
  @spec from_id(String.t()) :: String.t()
  def from_id(id) do
    id
    |> String.split(":")
    |> List.last()
    |> String.split("_", trim: true)
    |> Enum.map_join(" ", &upcase_first/1)
  end

  # Unlike String.capitalize/1 it leaves the other letters alone.
  defp upcase_first(word) do
    {first, rest} = String.split_at(word, 1)
    String.upcase(first) <> rest
  end

  @doc false
  # Nil stands for the name that the ID gives.
  def problem(nil), do: nil

  def problem(name) do
    unless is_binary(name) and String.printable?(name) and String.trim(name) == name and
             String.length(name) in 1..@longest and not String.contains?(name, "\n"),
           do: "a name is a text of 1 to #{@longest} characters"
  end
end
