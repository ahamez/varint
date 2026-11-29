defmodule Varint.Benchmark do
  import Bitwise

  @batch_size 256
  @widths [1, 2, 3, 5, 8, 9, 10, 19, 147]
  @root Path.expand("..", __DIR__)

  def run(args) do
    revision =
      case args do
        [] -> nil
        [revision] -> revision
        _ -> raise ArgumentError, "usage: MIX_ENV=bench mix run bench/varint.exs [git-revision]"
      end

    for {codec, signed?} <- [{Varint.LEB128, false}, {Varint.SLEB128, true}] do
      implementations = [{"current", codec}] ++ baseline(codec, revision)
      integers = integer_inputs(signed?)
      binaries = binary_inputs(integers, codec)

      for {operation, inputs} <- [encode: integers, decode: binaries] do
        IO.puts("\n#{inspect(codec)}.#{operation}/1")

        jobs =
          Map.new(implementations, fn {name, module} ->
            function = Function.capture(module, operation, 1)
            {name, fn batch -> Enum.each(batch, function) end}
          end)

        Benchee.run(jobs, inputs: inputs, warmup: 0.5, time: 1, memory_time: 0.25)
      end
    end
  end

  defp baseline(_codec, nil), do: []

  defp baseline(codec, revision) do
    name = codec |> Module.split() |> List.last()
    baseline = Module.concat(Varint.Benchmark, name)
    source = "#{revision}:lib/varint/#{String.downcase(name)}.ex"

    case System.cmd("git", ["show", "--end-of-options", source],
           cd: @root,
           stderr_to_stdout: true
         ) do
      {contents, 0} ->
        contents
        |> String.replace("defmodule #{inspect(codec)} do", "defmodule #{inspect(baseline)} do",
          global: false
        )
        |> Code.compile_string(source)

        [{"baseline (#{revision})", baseline}]

      {error, _} ->
        raise ArgumentError, "could not load #{source}: #{String.trim(error)}"
    end
  end

  defp integer_inputs(signed?) do
    seed = :rand.seed_s(:exsss, {10, 20, 30})
    sign_bits = if signed?, do: 1, else: 0

    for width <- @widths do
      max_bits = if(width == 10, do: 64, else: width * 7) - sign_bits
      min = if width == 1, do: 0, else: 1 <<< ((width - 1) * 7 - sign_bits)
      count = (1 <<< max_bits) - min
      range = if signed?, do: count * 2, else: count

      {batch, _} =
        Enum.map_reduce(1..@batch_size, seed, fn _, state ->
          {index, state} = :rand.uniform_s(range, state)
          value = if index <= count, do: min + index - 1, else: -(min + index - count)
          {value, state}
        end)

      {"#{width} #{if width == 1, do: "byte", else: "bytes"}", batch}
    end
  end

  defp binary_inputs(integers, codec) do
    tail = :binary.copy(<<1, 128, 255, 0>>, 32)

    Enum.map(integers, fn {label, batch} ->
      {label, Enum.map(batch, fn value -> codec.encode(value) <> tail end)}
    end)
  end
end

Varint.Benchmark.run(System.argv())
