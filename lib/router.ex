defmodule Router do
  alias Request
  alias Response

  @type method :: :get | :post | :put | :delete
  @type path_pattern :: String.t()
  @type handler ::
          (Request.t() -> {Request.t(), Response.t()})
          | (Request.t(), Response.t() | nil -> {Request.t(), Response.t() | nil})
  @type route_map :: %{path_pattern() => handler()}

  @type t :: %__MODULE__{
          get: route_map(),
          post: route_map(),
          put: route_map(),
          delete: route_map()
        }

  defstruct get: %{}, post: %{}, put: %{}, delete: %{}

  @doc ~S"""
  Adds a route with a handler to the router.

  ## Parameters
  - `router` - The router struct
  - `method` - HTTP method (`:get`, `:post`, `:put`, `:delete`)
  - `path` - URL path pattern (supports `:param` for dynamic segments)
  - `handler` - Handler function (1-arity or 2-arity)

  ## Examples

      Router.add_route(router, :get, "/users/:id",
        fn request ->
          {request, %Response{status_code: 200, body: "User #{request.params.id}"}}
        end
      )

  """
  @spec add_route(t(), method(), path_pattern(), handler()) :: t()
  def add_route(%Router{} = router, method, path, handler)
      when is_atom(method)
      when is_binary(path)
      when is_function(handler) do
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

  @doc """
  Matches an incoming request to a registered route pattern.

  Returns the handler and extracted URL parameters if a route matches,
  or nil if no route matches. Exact path matches are prioritized over patterns with parameters.

  ## Parameters
  - `router` - The router struct
  - `method` - HTTP method as an atom (`:get`, `:post`, etc.)
  - `path` - Request path to match

  ## Returns
  - `{handler, params}` - Matched handler and extracted params map
  - `nil` - No matching route found
  """
  @spec match_route(t(), method(), String.t()) :: {handler(), %{atom() => String.t()}} | nil
  def match_route(%Router{} = router, method, path)
      when is_atom(method)
      when is_binary(path) do
    routes = Map.get(router, method)

    if routes == nil do
      nil
    else
      segments = String.split(path, "/", trim: true)

      # Sort routes: exact matches first, then patterns
      sorted_routes =
        routes
        |> Enum.sort_by(fn {pattern, _handler} ->
          if String.contains?(pattern, ":"), do: 1, else: 0
        end)

      Enum.find_value(sorted_routes, fn {pattern, handler} ->
        pattern_segments = String.split(pattern, "/", trim: true)

        case match_segments(pattern_segments, segments, %{}) do
          {:ok, params} -> {handler, params}
          :not_matched -> nil
        end
      end)
    end
  end

  @doc """
  Handles an incoming TCP client connection.

  Receives the HTTP request, matches it to a route, executes the handler,
  and sends the response back to the client.

  ## Parameters
  - `router` - The router struct with registered routes
  - `client` - TCP client socket port
  """
  @spec handle_request(t(), port()) :: :ok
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
                request_with_params = %{request | params: params}

                # Execute handler
                {_final_request, response} = Handler.execute(handler, request_with_params, nil)

                if response do
                  :gen_tcp.send(client, Response.response_string(response))
                end

              nil ->
                :ok
            end
        end

      _ ->
        :ok
    end
  end
end
