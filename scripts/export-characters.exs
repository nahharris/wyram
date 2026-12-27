# Writes the models, poses, weapons, gadgets and projectiles of a packed plugin as the client gets them, one per line.
alias Wyram.Character.{Gadget, Model, Pose, Weapon}
[package, destination] = System.argv()
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)
%{game: game, content: content} = :erlang.binary_to_term(bytes).catalog
lines = fn values -> Enum.map_join(values, ",\n", &Jason.encode!/1) end
models = lines.(Enum.map(game.models, &Model.to_wire/1))
weapons = for %{kind: :weapon, data: weapon} <- content, do: weapon
gadgets = for %{kind: :gadget, data: gadget} <- content, do: gadget
used = Enum.map(weapons, & &1.style) ++ gadgets
held = for %{poses: poses} <- used, {_, id} <- poses, into: MapSet.new(), do: id
others = for %{kind: :pose, id: id, data: pose} <- content, id in held, do: pose
poses = lines.(Enum.map(Enum.uniq(game.poses ++ others), &Pose.to_wire/1))
weapons = lines.(Enum.map(weapons, &Weapon.to_wire/1))
gadgets = lines.(Enum.map(gadgets, &Gadget.to_wire/1))
projectiles = for %{kind: :projectile, data: projectile} <- content, do: projectile
projectiles = lines.(Enum.map(projectiles, &Map.take(&1, [:id, :boxes, :spin])))

File.write!(
  destination,
  ~s({"models":[\n#{models}\n],"poses":[\n#{poses}\n],"weapons":[\n#{weapons}\n],"gadgets":[\n#{gadgets}\n],"projectiles":[\n#{projectiles}\n]}\n)
)
