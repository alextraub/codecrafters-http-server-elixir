defmodule Http do
  alias Request
  alias Response
  alias Handler
  alias Router

  defstruct [:socket, :port, handlers: [], router: %Router{}]

  @type t :: %__MODULE__{
          socket: port() | nil,
          port: integer() | nil,
          handlers: [Handler.handler()],
          router: Router.t()
        }

  def listen(%Http{port: port, socket: nil} = server) when is_integer(port) and port > 0 do
    # You can use print statements as follows for debugging, they'll be visible when running tests.
    IO.puts("Logs from your program will appear here!")

    # Since the tester restarts your program quite often, setting SO_REUSEADDR
    # ensures that we don't run into 'Address already in use' errors
    {:ok, socket} = :gen_tcp.listen(port, [:binary, active: false, reuseaddr: true])

    updated_server = %{server | socket: socket, port: port}
    accept(updated_server)
  end

  def listen(port, %Http{port: nil, socket: nil} = server)
      when is_integer(port) and port > 0 do
    listen(%{server | port: port})
  end

  def accept(client, handlers) when is_port(client) when is_list(handlers) do
    case Port.info(client) do
      nil ->
        :ok

      _ ->
        case recv(client) do
          {:ok, %Request{} = request} ->
            case Handler.execute(handlers, {request, %Response{}}) do
              nil ->
                :ok

              {output_request, response} ->
                sanitized_response =
                  response |> Response.set_content_length()

                send = fn r -> :gen_tcp.send(client, "#{r}") end

                if output_request.headers["Connection"] == "close" do
                  sanitized_response =
                    Response.set_header(sanitized_response, "Connection", "close")

                  send.(sanitized_response)
                  :gen_tcp.close(client)
                else
                  send.(sanitized_response)
                  accept(client, handlers)
                end
            end

          _ ->
            :ok
        end
    end
  end

  defp accept(%Http{socket: socket, port: port, handlers: handlers} = server)
       when is_port(socket)
       when is_integer(port) and port > 0 do
    {:ok, client} = :gen_tcp.accept(socket)

    spawn(fn ->
      accept(client, handlers)
    end)

    accept(server)
  end

  defp recv(client)
       when is_port(client) do
    case :gen_tcp.recv(client, 0) do
      {:ok, nil} ->
        # Noop
        :ok

      {:ok, data} ->
        case Request.to_request(data) do
          {:ok, %Request{} = request} ->
            {:ok, request}

          {:ok, nil} ->
            # Noop
            :ok
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  def use_middleware(%Http{} = server, middleware) when is_function(middleware, 1) do
    %{server | handlers: server.handlers ++ [middleware]}
  end

  def add_route(%Http{router: router} = server, method, path, handler)
      when is_atom(method)
      when is_binary(path)
      when is_function(handler, 1) do
    updated_router = Router.add_route(router, method, path, handler)
    %{server | router: updated_router}
  end

  def get(%Http{} = server, path, handler)
      when is_binary(path)
      when is_function(handler, 1) do
    add_route(server, :get, path, handler)
  end

  def post(%Http{} = server, path, handler)
      when is_binary(path)
      when is_function(handler, 1) do
    add_route(server, :post, path, handler)
  end

  def put(%Http{} = server, path, handler)
      when is_binary(path)
      when is_function(handler, 1) do
    add_route(server, :put, path, handler)
  end

  def delete(%Http{} = server, path, handler)
      when is_binary(path)
      when is_function(handler, 1) do
    add_route(server, :delete, path, handler)
  end
end
