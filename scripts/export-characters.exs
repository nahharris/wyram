# Writes the models of a packed plugin as the client gets them, one per line.
[package, destination] = System.argv()
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)
game = :erlang.binary_to_term(bytes).catalog.game
lines = Enum.map_join(game.models, ",\n", &Jason.encode!(Wyram.Character.Model.to_wire(&1)))
File.write!(destination, "[\n" <> lines <> "\n]\n")
