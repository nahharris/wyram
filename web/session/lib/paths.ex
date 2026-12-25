defmodule Wyram.Engine.Paths do
  @moduledoc "Logical keys within one browser VM. No user directory or executable is opened."

  @spec data_dir() :: String.t()
  def data_dir, do: "session"

  @spec client_executable() :: no_return()
  def client_executable, do: raise("The browser has no native client executable")
end
