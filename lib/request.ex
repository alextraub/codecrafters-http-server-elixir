defmodule Request do
  defstruct [:method, path: "/", headers: %{}, params: %{}, body: ""]

  @type t :: %__MODULE__{
          method: atom() | nil,
          path: String.t(),
          headers: %{String.t() => String.t()},
          params: %{atom() => String.t()},
          body: String.t()
        }

  def to_request(data) when data == nil do
    {:ok, nil}
  end

  def to_request(data) when data == "" do
    {:ok, nil}
  end

  def to_request(data) when is_binary(data) do
    {ok, request} =
      case String.split(data, "\r\n\r\n", parts: 2) do
        [header | body] -> {:ok, [header | body]}
        _ -> {:error, []}
      end

    if ok == :error do
      {:error, nil}
    end

    [header, body] = request
    [request_line | headers_line] = String.split(header, "\r\n")
    [method, path, _version] = String.split(request_line, " ")

    headers =
      headers_line
      |> Enum.map(fn line ->
        [key, value] = String.split(line, ": ", parts: 2)
        {key, value}
      end)
      |> Enum.into(%{})

    {:ok,
     %Request{
       method: method |> String.downcase() |> String.to_atom(),
       path: path,
       headers: headers,
       body: to_string(body)
     }}
  end
end
