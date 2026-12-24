# Writes the models and poses of a packed plugin as the client gets them, one per line.
alias Wyram.Character.{Model, Pose}
[package, destination] = System.argv()
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)
game = :erlang.binary_to_term(bytes).catalog.game
lines = fn values -> Enum.map_join(values, ",\n", &Jason.encode!/1) end
models = lines.(Enum.map(game.models, &Model.to_wire/1))
poses = lines.(Enum.map(game.poses, &Pose.to_wire/1))
File.write!(destination, ~s({"models":[\n#{models}\n],"poses":[\n#{poses}\n]}\n))
