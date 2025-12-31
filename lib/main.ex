defmodule Server do
  use Application
  alias Request
  alias Response
  alias Router

  # Constants
  defp port, do: 4221

  def start(_type, _args) do
    Supervisor.start_link([{Task, fn -> Server.listen() end}], strategy: :one_for_one)
  end

  def accept(%Router{} = router, socket) when is_port(socket) do
    {:ok, client} = :gen_tcp.accept(socket)

    spawn(fn ->
      Router.handle_request(router, client)
      :gen_tcp.close(client)
    end)

    accept(router, socket)
  end

  @spec handle_get_file(Request.t()) :: Response.t()
  def handle_get_file(%Request{} = request) do
    ["--directory", base_path] = System.argv()
    file_path = Path.join([base_path, request.params[:file_path]])

    case File.read(file_path) do
      {:ok, content} ->
        %Response{
          status_code: 200,
          reason: "OK",
          headers: %{"Content-Type" => "application/octet-stream"},
          body: content
        }

      {:error, :enoent} ->
        %Response{
          status_code: 404,
          reason: "Not Found"
        }

      {:error, _reason} ->
        %Response{
          status_code: 500,
          reason: "Internal Server Error"
        }
    end
  end

  def handle_post_file(%Request{} = request) do
    ["--directory", base_path] = System.argv()
    file_path = Path.join([base_path, request.params[:file_path]])

    case File.write(file_path, request.body) do
      :ok ->
        %Response{
          status_code: 201,
          reason: "Created"
        }

      {:error, _reason} ->
        %Response{
          status_code: 500,
          reason: "Internal Server Error"
        }
    end
  end

  def listen() do
    # You can use print statements as follows for debugging, they'll be visible when running tests.
    IO.puts("Logs from your program will appear here!")

    # Since the tester restarts your program quite often, setting SO_REUSEADDR
    # ensures that we don't run into 'Address already in use' errors
    {:ok, socket} = :gen_tcp.listen(port(), [:binary, active: false, reuseaddr: true])

    # Define routes
    routes =
      %Router{}
      |> Router.add_route(
        :get,
        "/",
        fn request ->
          {request,
           %Response{
             status_code: 200,
             reason: "OK"
           }}
        end
      )
      |> Router.add_route(
        :get,
        "/user-agent",
        fn request ->
          {request,
           %Response{
             status_code: 200,
             reason: "OK",
             headers: %{"Content-Type" => "text/plain"},
             body: Map.get(request.headers, "User-Agent", "none")
           }}
        end
      )
      |> Router.add_route(
        :get,
        "/echo/:value",
        fn request ->
          {request,
           %Response{
             status_code: 200,
             reason: "OK",
             headers: %{"Content-Type" => "text/plain"},
             body: Map.get(request.params, :value, "")
           }}
        end
      )
      |> Router.add_route(
        :get,
        "/files/:file_path",
        fn request -> {request, Server.handle_get_file(request)} end
      )
      |> Router.add_route(
        :post,
        "/files/:file_path",
        fn request -> {request, Server.handle_post_file(request)} end
      )
      |> Router.add_route(
        :get,
        "/:catch_all",
        fn request ->
          {request,
           %Response{
             status_code: 404,
             reason: "Not Found"
           }}
        end
      )

    accept(routes, socket)
  end
end

defmodule CLI do
  def main(_args) do
    # Start the Server application
    {:ok, _pid} = Application.ensure_all_started(:codecrafters_http_server)

    # Run forever
    Process.sleep(:infinity)
  end
end
