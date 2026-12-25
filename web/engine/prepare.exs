defmodule BrowserSources do
  @moduledoc """
  Select the desktop modules at build time. Only the adapters below mix
  platform-specific code and shared functions. Keep them in the original modules
  so private calls and message handling still take exactly the same path.
  """
  @src Path.expand("../../apps/wyram_engine/lib/wyram/engine", __DIR__)
  @out Path.expand("_build/engine", __DIR__)
  @omit ~w(application paths region_save world_save)

  # A module in a folder keeps its place and its text. Only those on top have adapters.
  def prepare do
    File.rm_rf!(@out)

    for path <- Path.wildcard("#{@src}/**/*.ex"),
        name = path |> Path.relative_to(@src) |> Path.rootname(),
        name not in @omit do
      out = Path.join(@out, name <> ".ex")
      File.mkdir_p!(Path.dirname(out))
      File.write!(out, adapt(name, File.read!(path)))
    end
  end

  # Failing to find a unique boundary after an upstream change must fail the build.
  defp replace(text, first, last, replacement) do
    [prefix, tail] = String.split(text, first)
    [_, suffix] = String.split(tail, last)
    prefix <> replacement <> last <> suffix
  end

  defp adapt("plugin_manager", text) do
    text
    |> replace("  @moduledoc", "  def start_link", """
      @moduledoc false
      use GenServer
      alias Wyram.Character.{Model, Pose}
      alias Wyram.Engine.{Surfaces, WorldSave}

    """)
    |> replace(
      "  @doc false\n  def beam_module_name",
      "  def handle_call(:character_definitions",
      """
        @impl true
        def init(_), do: Wyram.Web.Official.open()

        @impl true
      """
    )
    |> replace("  defp scan(directory)", "\nend\n", "")
  end

  # Production ignores the worker environment. Start with less terrain to make
  # in the page's one Wasm instance. Keep the ordinary view packet and ring rules.
  defp adapt("chunk_stream", text) do
    replace(
      text,
      "  if Mix.env() == :prod do\n    def view_radius, do: 11\n",
      "  def view_radius(value) do",
      "  def view_radius, do: 4\n\n"
    )
  end

  defp adapt("client_port", text) do
    text
    |> replace("    Native,\n", "    PluginManager,", "")
    |> replace("  def init(_)", "  def handle_info(:initialize", """
      def init(_) do
        send(self(), :initialize)
        {:ok, initial_state(:wasm)}
      end

      @impl true
    """)
    |> replace("  def handle_info({port, {:data, bytes}}", "    case Jason.decode(bytes)", """
      def handle_info({:wasm, bytes}, state) do
        Popcorn.JS.send(:received)
    """)
    |> replace(
      "  def handle_info({port, {:exit_status, status}}",
      "  def handle_call(:snapshot",
      """
        @impl true
      """
    )
    # A sample of the sky waits in the one Wasm instance behind terrain. The port takes none
    # itself, so that it goes on reading input (`Wyram.Web.SkySamples`).
    |> replace(
      "  def handle_info(:sky, state) do\n",
      "  def handle_info({:stream_batch, ref}, %{stream_ref: ref, port: port} = state)",
      """
        def handle_info(:sky, state) do
          Process.send_after(self(), :sky, @sky_every)
          {:noreply, %{state | sky: Wyram.Web.SkySamples.refresh(state.sky, place(state))}}
        end

        def handle_info(:sky_changed, state),
          do: {:noreply, %{state | sky: Wyram.Web.SkySamples.changed(state.sky, place(state))}}

        def handle_info({ref, {:sky, sky}}, state) when is_reference(ref) do
          {samples, sky} = Wyram.Web.SkySamples.complete(state.sky, ref, sky, place(state))
          if sky, do: send_packet(state.port, Map.put(sky, :type, "sky"))
          {:noreply, %{state | sky: samples}}
        end

        def handle_info({:DOWN, ref, :process, _pid, reason}, %{sky: %{task: %{ref: ref}}} = state) do
          Logger.error("The sky was not sampled: \#{inspect(reason)}")
          {:noreply, %{state | sky: Wyram.Web.SkySamples.failed(state.sky, ref)}}
        end

      """
    )
    # After a change of time or weather. The handlers of both packets stay as they are.
    |> replace(
      "  defp send_sky(%{player: player} = state) do\n",
      "  defp initial_state(port) do",
      """
        defp send_sky(_state), do: send(self(), :sky_changed)

        defp place(%{player: nil}), do: {0, 0, 0}
        defp place(%{player: player}), do: {player.x, player.y, player.z}

      """
    )
    |> replace("    watch =\n", "    generation = World.generation()", "")
    |> replace(
      "      process_watch: watch,",
      "      chunk_protocol: 0,",
      "      sky: Wyram.Web.SkySamples.new(),\n"
    )
    |> replace("  # The engine and its client.", "  defp center(player)", "")
    |> replace("  defp send_payload(port, bytes)", "\nend\n", """
      defp send_payload(:wasm, bytes) do
        # Invalid UTF-8 keeps Popcorn from interpreting arbitrary packet bytes as text.
        packet = IO.iodata_to_binary([255, bytes])
        Popcorn.JS.run!("({packet}) => self.output(packet)", %{packet: packet}, timeout: :infinity)
      end
    """)
  end

  # Session reads cannot return damaged files. A lost store terminates the session.
  defp adapt("region", text) do
    replace(
      text,
      "      {:error, :invalid_region_save} ->",
      "    end\n  end\n\n  defp contents(state, clean)",
      ""
    )
  end

  # An owner asks the one Wasm instance, where its call can wait behind seconds of terrain.
  # Giving up after five seconds would end the session or leave a caller to ask again while
  # the first request is still on its way. An owner that dies still fails its caller at
  # once, and a call into the instance that never returns ends the session in `Core`.
  defp adapt("world", text) do
    text
    |> replace(
      "      error -> {:reply, error, state}",
      "    end\n  end\n\n  defp start_region(region)",
      ""
    )
    |> replace(
      "  defp call_region(region, message, timeout \\\\ 5_000) do",
      "\n    GenServer.call(owner(region), message, timeout)",
      "  defp call_region(region, message, timeout \\\\ :infinity) do"
    )
    |> replace(
      "      [{pid, _}] -> GenServer.call(pid, :edited_chunks)",
      "\n      [] -> saved_region(region, directory)",
      "      [{pid, _}] -> GenServer.call(pid, :edited_chunks, :infinity)"
    )
  end

  # The owner of the clock hands out what it knows, and whoever asks works out the sky. The
  # share of each biome comes from the one Wasm instance and can take seconds there. The
  # owner must not wait for it: the client port asks it to pass time and to set the weather.
  defp adapt("sky", text) do
    text
    |> replace(
      "  def at({x, y, z}, server \\\\ __MODULE__), do:",
      "\n\n  @doc \"Lets up to a day pass at once.\"",
      """
        def at({x, y, z}, server \\\\ __MODULE__),
          do: server |> GenServer.call(:state) |> sample({x, y, z})\
      """
    )
    |> replace(
      "  @impl true\n  def handle_call({:at, place}, _from, state) do\n",
      "    time = time(state)\n\n    shares = shares(state.generation, place)",
      "  defp sample(state, place) do\n"
    )
    |> replace(
      "    {:reply, sky, state}\n  end\n",
      "\n  def handle_call({:pass, hours}, _from, state),",
      """
          sky
        end

        @impl true
        def handle_call(:state, _from, state), do: {:reply, state, state}
      """
    )
  end

  defp adapt("native", text) do
    # Forward exactly the positional arguments declared by each voxel NIF. Retain the
    # Elixir sweep_bodies wrapper, including the engine's conversion to surface contacts.
    {:defmodule, _, [_, [do: {:__block__, _, forms}]]} = Code.string_to_quoted!(text)
    windows_only = [:raise_timer_resolution, :prefer_process, :watch_process, :process_status]

    # A function keeps the documentation and typespec declared just before it.
    {functions, []} =
      Enum.flat_map_reduce(forms, [], fn
        {:@, _, [{kind, _, _}]} = attribute, described when kind in [:doc, :spec] ->
          {[], described ++ [generator_handle(attribute)]}

        {:def, _, [{name, _, args}, body]} = form, described ->
          function =
            case body do
              [do: {{:., _, [:erlang, :nif_error]}, _, [:nif_not_loaded]}] ->
                args = Macro.generate_arguments(length(args || []), nil)

                quote do
                  def unquote(name)(unquote_splicing(args)),
                    do: Wyram.Web.Core.invoke(unquote(Atom.to_string(name)), unquote(args))
                end

              _ ->
                form
            end

          {if(name in windows_only, do: [], else: described ++ [function]), []}

        _other, _described ->
          {[], []}
      end)

    quote do
      defmodule Wyram.Engine.Native do
        @moduledoc "Packed voxel operations in this page's Wasm instance."
        alias Wyram.Engine.Surfaces

        @spec raise_timer_resolution() :: nil
        def raise_timer_resolution, do: nil
        unquote_splicing(functions)
      end
    end
    |> Macro.to_string()
  end

  defp adapt(_, text), do: text

  # The desktop generator is a NIF resource. The browser's is the number its Wasm
  # instance gave it, counted from one.
  defp generator_handle(spec) do
    Macro.prewalk(spec, fn
      {:reference, meta, []} -> {:pos_integer, meta, []}
      other -> other
    end)
  end
end

BrowserSources.prepare()
