defmodule Varint.SLEB128 do
  @moduledoc """
  This module provides functions to convert signed integers to and from SLEB128 encoded integers.

      iex> Varint.SLEB128.encode(-624485)
      <<155, 241, 89>>

      iex> Varint.SLEB128.decode(<<155, 241, 89>>)
      {-624485, <<>>}
  """

  import Bitwise

  @doc """
    Encodes a signed integer using SLEB128 compression.

      iex> Varint.SLEB128.encode(0)
      <<0>>

      iex> Varint.SLEB128.encode(1)
      <<1>>

      iex> Varint.SLEB128.encode(-1)
      <<127>>

      iex> Varint.SLEB128.encode(624485)
      <<229, 142, 38>>
  """
  @spec encode(integer) :: binary
  def encode(v) when v >= -(1 <<< 6) and v < 1 <<< 6,
    do: <<v &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 13) and v < 1 <<< 13,
    do: <<(v &&& 0x7F) ||| 0x80, v >>> 7 &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 20) and v < 1 <<< 20,
    do: <<(v &&& 0x7F) ||| 0x80, (v >>> 7 &&& 0x7F) ||| 0x80, v >>> 14 &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 27) and v < 1 <<< 27,
    do:
      <<(v &&& 0x7F) ||| 0x80, (v >>> 7 &&& 0x7F) ||| 0x80, (v >>> 14 &&& 0x7F) ||| 0x80,
        v >>> 21 &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 34) and v < 1 <<< 34,
    do:
      <<(v &&& 0x7F) ||| 0x80, (v >>> 7 &&& 0x7F) ||| 0x80, (v >>> 14 &&& 0x7F) ||| 0x80,
        (v >>> 21 &&& 0x7F) ||| 0x80, v >>> 28 &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 41) and v < 1 <<< 41,
    do:
      <<(v &&& 0x7F) ||| 0x80, (v >>> 7 &&& 0x7F) ||| 0x80, (v >>> 14 &&& 0x7F) ||| 0x80,
        (v >>> 21 &&& 0x7F) ||| 0x80, (v >>> 28 &&& 0x7F) ||| 0x80, v >>> 35 &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 48) and v < 1 <<< 48,
    do:
      <<(v &&& 0x7F) ||| 0x80, (v >>> 7 &&& 0x7F) ||| 0x80, (v >>> 14 &&& 0x7F) ||| 0x80,
        (v >>> 21 &&& 0x7F) ||| 0x80, (v >>> 28 &&& 0x7F) ||| 0x80, (v >>> 35 &&& 0x7F) ||| 0x80,
        v >>> 42 &&& 0x7F>>

  def encode(v) when v >= -(1 <<< 55) and v < 1 <<< 55,
    do:
      <<(v &&& 0x7F) ||| 0x80, (v >>> 7 &&& 0x7F) ||| 0x80, (v >>> 14 &&& 0x7F) ||| 0x80,
        (v >>> 21 &&& 0x7F) ||| 0x80, (v >>> 28 &&& 0x7F) ||| 0x80, (v >>> 35 &&& 0x7F) ||| 0x80,
        (v >>> 42 &&& 0x7F) ||| 0x80, v >>> 49 &&& 0x7F>>

  # Extract the payload groups together to avoid repeatedly shifting a large integer.
  def encode(v) when is_integer(v) and v >= -(1 <<< 62) and v < 1 <<< 62 do
    <<byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7, byte0::7>> =
      <<v::63>>

    <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
      byte5::7, 1::1, byte6::7, 1::1, byte7::7, 0::1, byte8::7>>
  end

  def encode(v) when is_integer(v) and v >= -(1 <<< 69) and v < 1 <<< 69 do
    <<byte9::7, byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7,
      byte0::7>> = <<v::70>>

    <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
      byte5::7, 1::1, byte6::7, 1::1, byte7::7, 1::1, byte8::7, 0::1, byte9::7>>
  end

  def encode(v) when is_integer(v), do: encode_chunks(v, <<>>)

  @doc """
    Decodes SLEB128 encoded bytes to a signed integer.

    Returns a tuple where the first element is the decoded value and the second
    element the bytes which have not been parsed.

    This function will raise `ArgumentError` if the given `b` is not a valid SLEB128 integer.

      iex> Varint.SLEB128.decode(<<229, 142, 38>>)
      {624485, <<>>}

      iex> Varint.SLEB128.decode(<<229, 142, 38, 0>>)
      {624485, <<0>>}

      iex> Varint.SLEB128.decode(<<0>>)
      {0, <<>>}

      iex> Varint.SLEB128.decode(<<127>>)
      {-1, <<>>}

      iex> Varint.SLEB128.decode(<<128>>)
      ** (ArgumentError) not a valid SLEB128 encoded integer
  """
  @spec decode(binary) :: {integer, binary}
  def decode(<<0::1, byte0::signed-7, rest::binary>>), do: {byte0, rest}

  def decode(<<1::1, byte0::7, 0::1, byte1::signed-7, rest::binary>>),
    do: {byte0 ||| byte1 <<< 7, rest}

  def decode(<<1::1, byte0::7, 1::1, byte1::7, 0::1, byte2::signed-7, rest::binary>>),
    do: {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 0::1, byte3::signed-7, rest::binary>>
      ),
      do: {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 0::1, byte4::signed-7,
          rest::binary>>
      ),
      do: {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 0::1,
          byte5::signed-7, rest::binary>>
      ) do
    value =
      byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35

    {value, rest}
  end

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 0::1, byte6::signed-7, rest::binary>>
      ),
      do:
        {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35 |||
           byte6 <<< 42, rest}

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 0::1, byte7::signed-7, rest::binary>>
      ),
      do:
        {byte0 ||| byte1 <<< 7 ||| byte2 <<< 14 ||| byte3 <<< 21 ||| byte4 <<< 28 ||| byte5 <<< 35 |||
           byte6 <<< 42 ||| byte7 <<< 49, rest}

  # Reassemble the high-width results with a single integer extraction.
  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 1::1, byte7::7, 0::1, byte8::7, rest::binary>>
      ) do
    <<value::signed-63>> =
      <<byte8::7, byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7, byte0::7>>

    {value, rest}
  end

  def decode(
        <<1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1, byte4::7, 1::1,
          byte5::7, 1::1, byte6::7, 1::1, byte7::7, 1::1, byte8::7, 0::1, byte9::7, rest::binary>>
      ) do
    <<value::signed-70>> =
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

  def decode(_), do: raise(ArgumentError, "not a valid SLEB128 encoded integer")

  @doc """
  Decodes a binary of consecutive signed SLEB128 integers into a list in input order.

  Returns `[]` for an empty binary. Raises `ArgumentError` for non-binary input or
  an incomplete trailing integer.

      iex> Varint.SLEB128.decode_batch(<<127, 191, 127, 1>>)
      [-1, -65, 1]

      iex> Varint.SLEB128.decode_batch(<<>>)
      []
  """
  @spec decode_batch(binary) :: [integer]
  def decode_batch(<<>>), do: []

  def decode_batch(
        <<0::1, first::signed-7, 0::1, second::signed-7, 0::1, third::signed-7, 0::1,
          fourth::signed-7, rest::binary>>
      ),
      do: [first, second, third, fourth | decode_batch(rest)]

  def decode_batch(<<0::1, byte::signed-7, rest::binary>>),
    do: [byte | decode_batch(rest)]

  def decode_batch(<<1::1, low::7, 0::1, high::signed-7, rest::binary>>),
    do: [low ||| high <<< 7 | decode_batch(rest)]

  def decode_batch(<<1::1, low::7, 1::1, middle::7, 0::1, high::signed-7, rest::binary>>),
    do: [low ||| middle <<< 7 ||| high <<< 14 | decode_batch(rest)]

  def decode_batch(input) do
    {value, rest} = decode(input)
    [value | decode_batch(rest)]
  end

  # -- Private

  @spec encode_chunks(integer, binary) :: binary
  defp encode_chunks(v, acc) when v >= -(1 <<< 55) and v < 1 <<< 55,
    do: <<acc::binary, encode(v)::binary>>

  defp encode_chunks(v, acc) do
    next = v >>> 56
    <<byte7::7, byte6::7, byte5::7, byte4::7, byte3::7, byte2::7, byte1::7, byte0::7>> = <<v::56>>

    encode_chunks(
      next,
      <<acc::binary, 1::1, byte0::7, 1::1, byte1::7, 1::1, byte2::7, 1::1, byte3::7, 1::1,
        byte4::7, 1::1, byte5::7, 1::1, byte6::7, 1::1, byte7::7>>
    )
  end

  @spec decode_chunks(binary, non_neg_integer, non_neg_integer) :: {integer, binary}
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

  defp decode_chunks(<<0::1, byte::signed-7, rest::binary>>, value, shift),
    do: {value ||| byte <<< shift, rest}

  defp decode_chunks(<<1::1, byte::7, rest::binary>>, value, shift),
    do: decode_chunks(rest, value ||| byte <<< shift, shift + 7)

  defp decode_chunks(_, _, _), do: raise(ArgumentError, "not a valid SLEB128 encoded integer")
end
