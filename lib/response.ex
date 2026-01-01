defmodule Response do
  defstruct [:status_code, :reason, :body, headers: %{}]

  @type t :: %__MODULE__{
          status_code: integer() | nil,
          reason: String.t() | nil,
          body: String.t() | binary() | nil,
          headers: %{String.t() => String.t()}
        }

  def set_header(%Response{} = response, key, value)
      when is_binary(key) do
    %{
      response
      | headers: Map.put(response.headers, key, value)
    }
  end

  def set_content_length(%Response{body: body} = response) do
    response
    |> set_header(
      "Content-Length",
      case body do
        nil -> 0
        _ -> byte_size("#{body}")
      end
    )
  end

  defimpl String.Chars, for: Response do
    import Kernel, except: [to_string: 1]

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

  def content_type(%Response{} = response, type \\ "text/plain") do
    response |> set_header("Content-Type", type)
  end
end
