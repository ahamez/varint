defmodule Varint.LEB128 do
  @moduledoc """
  This module provides functions to convert unsigned integers to and from LEB128 encoded integers.

      iex> Varint.LEB128.encode(12345)
      <<185, 96>>

      iex> Varint.LEB128.decode(<<185, 96>>)
      {12345, <<>>}

  Note that if you intend to work with signed integers, you'll need the Zigzag module as well:

      iex> -10 |> Varint.Zigzag.encode() |> Varint.LEB128.encode()
      <<19>>

      iex> <<19>> |> Varint.LEB128.decode() |> elem(0) |> Varint.Zigzag.decode()
      -10
  """

  import Bitwise

  @doc """
    Encodes an unsigned integer using LEB128 compression.

      iex> Varint.LEB128.encode(300)
      <<172, 2>>

      iex> Varint.LEB128.encode(0)
      <<0>>

      iex> Varint.LEB128.encode(1)
      <<1>>
  """
  @spec encode(non_neg_integer) :: binary
  def encode(v) when v < 1 <<< 7,
    do: <<v>>

  def encode(v) when v < 1 <<< 14,
    do: <<1::1, v::7, v >>> 7>>

  def encode(v) when v < 1 <<< 21,
    do: <<1::1, v::7, 1::1, v >>> 7::7, v >>> 14>>

  def encode(v) when v < 1 <<< 28,
    do: <<1::1, v::7, 1::1, v >>> 7::7, 1::1, v >>> 14::7, v >>> 21>>

  def encode(v) when v < 1 <<< 35,
    do: <<1::1, v::7, 1::1, v >>> 7::7, 1::1, v >>> 14::7, 1::1, v >>> 21::7, v >>> 28>>

  def encode(v) when v < 1 <<< 42,
    do:
      <<1::1, v::7, 1::1, v >>> 7::7, 1::1, v >>> 14::7, 1::1, v >>> 21::7, 1::1, v >>> 28::7,
        v >>> 35>>

  def encode(v) when v < 1 <<< 49,
    do:
      <<1::1, v::7, 1::1, v >>> 7::7, 1::1, v >>> 14::7, 1::1, v >>> 21::7, 1::1, v >>> 28::7,
        1::1, v >>> 35::7, v >>> 42>>

  def encode(v) when v < 1 <<< 56,
    do:
      <<1::1, v::7, 1::1, v >>> 7::7, 1::1, v >>> 14::7, 1::1, v >>> 21::7, 1::1, v >>> 28::7,
        1::1, v >>> 35::7, 1::1, v >>> 42::7, v >>> 49>>

  # Extract the payload groups together to avoid repeatedly shifting a large integer.
  def encode(v) when is_integer(v) and v < 1 <<< 63 do
    <<byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7, byte0::7>> =
      <<v::63>>

    <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
      byte5::7, 1::1, byte6::7, 1::1, byte7::7, 0::1, byte8::7>>
  end

  def encode(v) when is_integer(v) and v < 1 <<< 70 do
    <<byte9::7, byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7,
      byte0::7>> = <<v::70>>

    <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
      byte5::7, 1::1, byte6::7, 1::1, byte7::7, 1::1, byte8::7, 0::1, byte9::7>>
  end

  def encode(v), do: encode_chunks(v, <<>>)

  @doc """
    Decodes LEB128 encoded bytes to an unsigned integer.

    Returns a tuple where the first element is the decoded value and the second
    element the bytes which have not been parsed.

    This function will raise `ArgumentError` if the given `b` is not a valid LEB128 integer.

      iex> Varint.LEB128.decode(<<172, 2>>)
      {300, <<>>}

      iex> Varint.LEB128.decode(<<172, 2, 0>>)
      {300, <<0>>}

      iex> Varint.LEB128.decode(<<0>>)
      {0, <<>>}

      iex> Varint.LEB128.decode(<<1>>)
      {1, <<>>}

      iex> Varint.LEB128.decode(<<218>>)
      ** (ArgumentError) not a valid LEB128 encoded integer
  """
  @spec decode(binary) :: {non_neg_integer, binary}
  def decode(<<0::1, byte0::7, rest::binary>>), do: {byte0, rest}
  def decode(<<1::1, byte0::7, 0::1, byte1::7, rest::binary>>), do: {byte0 ||| byte1 <<< 7, rest}

  def decode(<<1::1, byte0::7, 1::1, byte1::7, 0::1, byte2::7, rest::binary>>),
    do: {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14, rest}

  def decode(<<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 0::1, byte3::7, rest::binary>>),
    do: {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 0::1, byte4::7,
          rest::binary>>
      ),
      do: {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 0::1,
          byte5::7, rest::binary>>
      ) do
    value =
      byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35

    {value, rest}
  end

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 0::1, byte6::7, rest::binary>>
      ),
      do:
        {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35 |||
           byte6 <<< 42, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 0::1, byte7::7, rest::binary>>
      ),
      do:
        {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35 |||
           byte6 <<< 42 ||| byte7 <<< 49, rest}

  # Reassemble the high-width results with a single integer extraction.
  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 1::1, byte7::7, 0::1, byte8::7, rest::binary>>
      ) do
    <<value::63>> =
      <<byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7, byte0::7>>

    {value, rest}
  end

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 1::1, byte7::7, 1::1, byte8::7, 0::1, byte9::7, rest::binary>>
      ) do
    <<value::70>> =
      <<byte9::7, byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7,
        byte0::7>>

    {value, rest}
  end

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 1::1, byte7::7, rest::binary>>
      ),
      do:
        decode_chunks(
          rest,
          byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 |||
            byte5 <<< 35 ||| byte6 <<< 42 ||| byte7 <<< 49,
          56
        )

  def decode(_), do: raise(ArgumentError, "not a valid LEB128 encoded integer")

  @doc """
  Decodes a binary of consecutive unsigned LEB128 integers into a list in input order.

  Returns `[]` for an empty binary. Raises `ArgumentError` for non-binary input or
  an incomplete trailing integer.

      iex> Varint.LEB128.decode_batch(<<1, 172, 2, 0>>)
      [1, 300, 0]

      iex> Varint.LEB128.decode_batch(<<>>)
      []
  """
  @spec decode_batch(binary) :: [non_neg_integer]
  def decode_batch(<<>>), do: []

  def decode_batch(
        <<0::1, first::7, 0::1, second::7, 0::1, third::7, 0::1, fourth::7, rest::binary>>
      ),
      do: [first, second, third, fourth | decode_batch(rest)]

  def decode_batch(<<0::1, byte::7, rest::binary>>),
    do: [byte | decode_batch(rest)]

  def decode_batch(<<1::1, low::7, 0::1, high::7, rest::binary>>),
    do: [low ||| high <<< 7 | decode_batch(rest)]

  def decode_batch(<<1::1, low::7, 1::1, middle::7, 0::1, high::7, rest::binary>>),
    do: [low ||| middle <<< 7 ||| high <<< 14 | decode_batch(rest)]

  def decode_batch(input) do
    {value, rest} = decode(input)
    [value | decode_batch(rest)]
  end

  # -- Private

  @spec encode_chunks(non_neg_integer, binary) :: binary
  defp encode_chunks(v, acc) when v < 1 <<< 56, do: <<acc::binary, encode(v)::binary>>

  defp encode_chunks(v, acc) do
    next = v >>> 56
    <<byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7, byte0::7>> = <<v::56>>

    encode_chunks(
      next,
      <<acc::binary, 1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1,
        byte4::7, 1::1, byte5::7, 1::1, byte6::7, 1::1, byte7::7>>
    )
  end

  @spec decode_chunks(binary, non_neg_integer, non_neg_integer) :: {non_neg_integer, binary}
  defp decode_chunks(
         <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
           byte5::7, 1::1, byte6::7, 1::1, byte7::7, rest::binary>>,
         value,
         shift
       ) do
    chunk =
      byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35 |||
        byte6 <<< 42 ||| byte7 <<< 49

    decode_chunks(rest, value ||| chunk <<< shift, shift + 56)
  end

  defp decode_chunks(<<0::1, byte::7, rest::binary>>, value, shift),
    do: {value ||| byte <<< shift, rest}

  defp decode_chunks(<<1::1, byte::7, rest::binary>>, value, shift),
    do: decode_chunks(rest, value ||| byte <<< shift, shift + 7)

  defp decode_chunks(_, _, _), do: raise(ArgumentError, "not a valid LEB128 encoded integer")
end
