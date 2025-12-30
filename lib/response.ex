defmodule Response do
  defstruct [:status_code, :reason, :body, headers: %{}]

  defimpl String.Chars, for: Response do
    def to_string(%Response{
          status_code: status_code,
          reason: reason,
          headers: headers,
          body: body
        }) do
      status_line =
        case reason do
          nil -> "HTTP/1.1 #{status_code}"
          _ -> "HTTP/1.1 #{status_code} #{reason}"
        end

      headers_string =
        headers
        |> Enum.map(fn {key, value} -> "#{key}: #{value}\r\n" end)
        |> Enum.join()

      body_line =
        case body do
          nil -> ""
          _ -> "#{body}"
        end

      "#{status_line}\r\n#{headers_string}\r\n#{body_line}"
    end
  end
end
