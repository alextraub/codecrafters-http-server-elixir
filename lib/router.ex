defmodule Router do
  defstruct get: %{}, post: %{}, put: %{}, delete: %{}

  def add_route(%Router{} = router, method, path, handler)
      when is_atom(method)
      when is_binary(path)
      # passes a request to the handler function
      when is_function(handler, 1) do
    updated_routes =
      case method do
        :get -> Map.put(router.get, path, handler)
        :post -> Map.put(router.post, path, handler)
        :put -> Map.put(router.put, path, handler)
        :delete -> Map.put(router.delete, path, handler)
        _ -> %{}
      end

    case method do
      :get -> %Router{router | get: updated_routes}
      :post -> %Router{router | post: updated_routes}
      :put -> %Router{router | put: updated_routes}
      :delete -> %Router{router | delete: updated_routes}
      _ -> router
    end
  end

  defp match_segments([], [], params), do: {:ok, params}
  defp match_segments([], _path, _params), do: :not_matched
  defp match_segments(_pattern, [], _params), do: :not_matched

  defp match_segments([pattern_seg | rest_segments], [path_seg | rest_path], params) do
    cond do
      String.starts_with?(pattern_seg, ":") ->
        param_name = String.trim_leading(pattern_seg, ":") |> String.to_atom()
        new_params = Map.put(params, param_name, path_seg)
        match_segments(rest_segments, rest_path, new_params)

      # Exact match
      pattern_seg == path_seg ->
        match_segments(rest_segments, rest_path, params)

      true ->
        :not_matched
    end
  end

  def match_route(%Router{} = router, method, path)
      when is_atom(method)
      when is_binary(path) do
    handlers = Map.get(router, method)

    if handlers == nil do
      nil
    else
      segments = String.split(path, "/", trim: true)

      # Sort routes: exact matches first, then patterns
      sorted_handlers =
        handlers
        |> Enum.sort_by(fn {pattern, _handler} ->
          if String.contains?(pattern, ":"), do: 1, else: 0
        end)

      Enum.find_value(sorted_handlers, fn {pattern, handler} ->
        pattern_segments = String.split(pattern, "/", trim: true)

        case match_segments(pattern_segments, segments, %{}) do
          {:ok, params} -> {handler, params}
          :not_matched -> nil
        end
      end)
    end
  end

  def handle_request(%Router{} = router, client) when is_port(client) do
    case :gen_tcp.recv(client, 0) do
      {:ok, nil} ->
        :ok

      {:ok, data} ->
        case Request.to_request(data) do
          {:ok, nil} ->
            :ok

          {:ok, request} ->
            case match_route(router, request.method, request.path) do
              {handler, params} ->
                response = handler.(%{request | params: params})

                use_gzip =
                  Map.get(request.headers, "Accept-Encoding", "")
                  |> String.split(",")
                  |> Enum.map(&String.trim/1)
                  |> Enum.member?("gzip")

                updated_headers =
                  case use_gzip do
                    true -> Map.put(response.headers, "Content-Encoding", "gzip")
                    false -> response.headers
                  end

                updated_body =
                  case use_gzip do
                    true -> :zlib.gzip(response.body || "")
                    false -> response.body
                  end

                :gen_tcp.send(
                  client,
                  Response.response_string(%{
                    response
                    | body: updated_body,
                      headers: updated_headers
                  })
                )

              nil ->
                :ok
            end
        end

      _ ->
        :ok
    end
  end
end
