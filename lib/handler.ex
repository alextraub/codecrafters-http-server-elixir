defmodule Handler do
  @moduledoc """
  Generic handler concept that normalizes functions taking requests and responses.

  A handler can be:
  - A 2-arity function: `fn request, response -> {request, response} end`
  - A 1-arity function: `fn request -> {request, response} end` (when response is nil)

  The Handler module normalizes both forms to work seamlessly in pipelines.
  """

  alias Request
  alias Response

  @type handler_1 :: (Request.t() -> {Request.t(), Response.t()})
  @type handler_2 :: (Request.t(), Response.t() | nil -> {Request.t(), Response.t() | nil})
  @type handler :: handler_1() | handler_2()

  @doc """
  Executes a handler, normalizing 1-arity and 2-arity functions.

  If the handler is 1-arity and response is nil, calls it with just the request.
  Otherwise, calls it with both request and response.
  """
  @spec execute(handler(), Request.t(), Response.t() | nil) ::
          {Request.t(), Response.t() | nil}
  def execute(handler, request, response) do
    normalized = normalize(handler)
    normalized.(request, response)
  end

  # Normalizes a handler to always be a 2-arity function.
  # Converts 1-arity handlers to 2-arity by ignoring the response parameter when nil.
  @spec normalize(handler()) :: handler_2()
  defp normalize(handler) when is_function(handler, 1) do
    fn request, response ->
      if response == nil do
        handler.(request)
      else
        {request, response}
      end
    end
  end

  defp normalize(handler) when is_function(handler, 2) do
    handler
  end
end
