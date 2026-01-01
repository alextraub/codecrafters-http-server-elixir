defmodule Handler do
  alias Request
  alias Response

  @type handler :: ({Request.t(), Response.t()} -> {Request.t(), Response.t()} | nil)

  def execute([], {%Request{} = request, %Response{} = response}) do
    {request, response}
  end

  @spec execute([handler()], {Request.t(), Response.t()}) ::
          {Request.t(), Response.t()} | nil
  def execute(handlers, {%Request{} = request, %Response{} = response})
      when is_list(handlers) do
    case hd(handlers).({request, response}) do
      nil -> nil
      result -> execute(tl(handlers), result)
    end
  end

  @spec execute(handler(), {Request.t(), Response.t()}) ::
          {Request.t(), Response.t()} | nil
  def execute(handler, {%Request{} = request, %Response{} = response})
      when is_function(handler, 1) do
    case handler.({request, response}) do
      nil -> nil
      result -> result
    end
  end
end
