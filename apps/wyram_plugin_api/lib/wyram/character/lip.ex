defmodule Wyram.Character.Lip do
  @moduledoc false
  # Walks a creature up a low lip, such as a layer of leaves or the edge of mud. The lip stopped its
  # sweep, so the same way is tried again from a little higher: straight up, then across and back
  # down. Both are ordinary sweeps of the whole body, so it needs room for its head all the way.
  alias Wyram.Character.{Contact, Runner}

  # How high a creature steps, in blocks.
  @height 0.25
  # Ways to move that keep the feet on the ground. Everything else meets a lip like a wall.
  @walking [:walk, :run, :sneak, :crawl]
  @same 1.0e-6
  # Less than any way that counts, times the length of a step.
  @further 1.0e-9

  @doc false
  # Whether a creature that walks on dry ground met something that can be a lip. The face of a higher
  # block shows more area than a lip can have, so leaning on a wall asks nothing more.
  def meets?(
        %{grounded: true, action: nil, carried: false, mode: mode, radius: radius},
        %Contact{grounded: true, unavailable: false, immersion: nil} = contact
      )
      when mode in @walking do
    {x, _, z} = contact.touched
    low?(x, radius) or low?(z, radius)
  end

  def meets?(_creature, _contact), do: false

  defp low?(nil, _radius), do: false
  defp low?(touch, radius), do: touch.area <= 2 * radius * @height + @same

  @doc false
  def rise({from, _, radius, height}), do: {from, {0.0, @height, 0.0}, radius, height}

  @doc false
  # The way across from where the rise ended, and down as far as the first sweep would have gone.
  def across({{_, y, _}, {dx, dy, dz}, radius, height} = sweep, risen) do
    {_, by, _, _} = rise(sweep)
    {_, top, _} = from = Contact.new(risen, by).position
    {from, {dx, dy - (top - y), dz}, radius, height}
  end

  @doc false
  # The contact on top of the lip, or the one before it when the creature gets no further that way.
  def contact(creature, {from, by, _, _}, before, across, result) do
    after_lip = Runner.contact(creature, across, result)

    if after_lip.grounded and elem(after_lip.position, 1) > elem(from, 1) + @same and
         along(after_lip.position, from, by) > along(before.position, from, by) + @further,
       do: after_lip,
       else: before
  end

  defp along({x, _, z}, {from_x, _, from_z}, {dx, _, dz}),
    do: (x - from_x) * dx + (z - from_z) * dz
end
