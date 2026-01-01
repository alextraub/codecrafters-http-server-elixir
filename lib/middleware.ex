defmodule Middleware do
  alias Handler
  alias Request
  alias Response

  def compression_middleware({%Request{} = request, %Response{} = response}) do
    case Map.get(request.headers, "Accept-Encoding") do
      encodings when is_binary(encodings) ->
        if String.match?(encodings, ~r/\bgzip\b/) do
          {request,
           %{
             response
             | body: :zlib.gzip("#{response.body}")
           }
           |> Response.set_header("Content-Encoding", "gzip")}
        else
          {request, response}
        end

      _ ->
        {request, response}
    end
  end
end
