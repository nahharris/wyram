defmodule Wyram.Engine.Paths do
  @moduledoc "Logical keys within one browser VM. No user directory or executable is opened."

  def data_dir, do: "session"
  def client_executable, do: raise("The browser has no native client executable")
end
