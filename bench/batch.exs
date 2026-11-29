defmodule Varint.Benchmark.Batch do
  import Bitwise

  @buffer_count 16
  @sizes [16, 64, 256, 1024]

  def run do
    for {codec, signed?} <- [{Varint.LEB128, false}, {Varint.SLEB128, true}] do
      inputs = inputs(codec, signed?)
      batch_decoder = Function.capture(codec, :decode_batch, 1)
      decode = Function.capture(codec, :decode, 1)
      scalar_loop = fn binary -> decode_with_scalars(binary, decode) end

      verify_inputs!(inputs, scalar_loop, batch_decoder)

      jobs = %{
        "decode_batch/1" => fn buffers -> Enum.each(buffers, batch_decoder) end,
        "decode/1 loop" => fn buffers -> Enum.each(buffers, scalar_loop) end
      }

      IO.puts("\n#{inspect(codec)} batch decode, #{@buffer_count} buffers per iteration")
      Benchee.run(jobs, inputs: inputs, warmup: 0.3, time: 0.9)
    end
  end

  defp verify_inputs!(inputs, scalar_loop, batch_decoder) do
    for {scenario, buffers} <- inputs, buffer <- buffers do
      if batch_decoder.(buffer) != scalar_loop.(buffer) do
        raise "batch and scalar decoding disagree for #{scenario}"
      end
    end
  end

  defp decode_with_scalars(<<>>, _decode), do: []

  defp decode_with_scalars(binary, decode) do
    {value, rest} = decode.(binary)
    [value | decode_with_scalars(rest, decode)]
  end

  defp inputs(codec, signed?) do
    seed = :rand.seed_s(:exsss, {17, 31, 53})

    for {label, distribution} <- [{"one-byte", :one_byte}, {"mixed 1-3 bytes", :mixed}],
        size <- @sizes do
      {buffers, _seed} =
        Enum.map_reduce(1..@buffer_count, seed, fn _, state ->
          {encoded, state} =
            Enum.map_reduce(1..size, state, fn _, state ->
              {width, state} = sample_width(distribution, state)
              {value, state} = sample_value(width, signed?, state)
              {codec.encode(value), state}
            end)

          {IO.iodata_to_binary(encoded), state}
        end)

      {"#{size} values, #{label}", buffers}
    end
  end

  defp sample_width(:one_byte, state), do: {1, state}

  defp sample_width(:mixed, state) do
    {sample, state} = :rand.uniform_s(100, state)

    case sample do
      sample when sample <= 80 -> {1, state}
      sample when sample <= 95 -> {2, state}
      _ -> {3, state}
    end
  end

  defp sample_value(width, signed?, state) do
    sign_bits = if signed?, do: 1, else: 0
    min = if width == 1, do: 0, else: 1 <<< ((width - 1) * 7 - sign_bits)
    count = (1 <<< (width * 7 - sign_bits)) - min
    range = if signed?, do: count * 2, else: count
    {index, state} = :rand.uniform_s(range, state)
    value = if index <= count, do: min + index - 1, else: -(min + index - count)
    {value, state}
  end
end

Varint.Benchmark.Batch.run()
