defmodule Server do
  use Application
  alias Request
  alias Response
  alias Router
  alias Http
  alias Middleware

  def start(_type, _args) do
    Supervisor.start_link([{Task, fn -> Server.create_server() |> Http.listen() end}],
      strategy: :one_for_one
    )
  end

  def create_server() do
    server = %Http{port: 4221} |> add_routes()

    server
    |> Http.use_middleware(Router.create_routing_middleware(server.router))
    |> Http.use_middleware(&Middleware.compression_middleware/1)
  end

  defp add_routes(%Http{} = server) do
    server
    |> Http.get("/", &Server.Routes.index/1)
    |> Http.get("/user-agent", &Server.Routes.user_agent/1)
    |> Http.get("/echo/:value", &Server.Routes.echo/1)
    |> Http.get("/files/:file_path", &Server.Routes.get_file/1)
    |> Http.post("/files/:file_path", &Server.Routes.post_file/1)
    |> Http.get("/:catch_all", &Server.Routes.not_found/1)
  end

  defmodule Routes do
    def index({%Request{} = request, %Response{} = response}) do
      {request, %{response | status_code: 200, reason: "OK"}}
    end

    def user_agent({%Request{headers: headers} = request, %Response{} = response}) do
      {request,
       %{response | status_code: 200, reason: "OK", body: headers["User-Agent"]}
       |> Response.content_type("text/plain")}
    end

    def echo({%Request{params: %{:value => value}} = request, %Response{} = response}) do
      {request,
       %{response | status_code: 200, reason: "OK", body: value}
       |> Response.content_type("text/plain")}
    end

    def not_found({%Request{} = request, %Response{} = response}) do
      {request, %{response | status_code: 404, reason: "Not Found"}}
    end

    def get_file(
          {%Request{params: %{:file_path => relative_path}} = request, %Response{} = response}
        ) do
      ["--directory", base_path] = System.argv()
      file_path = Path.join([base_path, relative_path])

      updated_response =
        case File.read(file_path) do
          {:ok, content} ->
            %{
              response
              | status_code: 200,
                reason: "OK",
                body: content
            }
            |> Response.content_type("application/octet-stream")

          {:error, :enoent} ->
            %{
              response
              | status_code: 404,
                reason: "Not Found"
            }

          {:error, _reason} ->
            %{
              response
              | status_code: 500,
                reason: "Internal Server Error"
            }
        end

      {request, updated_response}
    end

    def post_file(
          {%Request{body: body, params: %{:file_path => relative_path}} = request,
           %Response{} = response}
        ) do
      ["--directory", base_path] = System.argv()
      file_path = Path.join([base_path, relative_path])

      updated_response =
        case File.write(file_path, body) do
          :ok ->
            %{
              response
              | status_code: 201,
                reason: "Created"
            }

          {:error, _reason} ->
            %{
              response
              | status_code: 500,
                reason: "Internal Server Error"
            }
        end

      {request, updated_response}
    end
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
