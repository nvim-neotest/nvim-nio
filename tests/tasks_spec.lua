local tasks = require("nio.tasks")
local nio = require("nio")
local a = nio.tests

describe("task", function()
  a.it("provides result in callback", function()
    local result
    tasks.run(function()
      nio.sleep(5)
      return "test"
    end, function(_, result_)
      result = result_
    end)
    nio.sleep(10)
    assert.equals("test", result)
  end)

  a.it("cancels", function()
    local err
    local task = tasks.run(function()
      nio.sleep(10)
      return "test"
    end, function(_, err_)
      err = err_
    end)
    task.cancel()
    nio.sleep(10)
    assert.True(vim.endswith(vim.split(err, "\n")[1], "Task was cancelled"))
  end)

  a.it("cancels children", function()
    local should_be_nil
    local task = tasks.run(function()
      tasks.run(function()
        nio.sleep(10)
        should_be_nil = "not nil"
      end)
      nio.sleep(10)
    end)
    task.cancel()
    nio.sleep(20)
    assert.Nil(should_be_nil)
  end)

  a.it("cancels immediately", function()
    local cancelled = nio.control.future()
    local start = os.time()
    local reached_end = false

    local task = tasks.run(function()
      nio.sleep(1000)
      reached_end = true
    end, function()
      cancelled.set(os.time())
    end)
    task.cancel()
    local cancel_time = cancelled.wait()

    assert.False(reached_end)
    assert.Equal(cancel_time - start, 0)
  end)

  a.it("assigns parent task", function()
    local current = tasks.current_task()
    local task = tasks.run(function()
      return "test"
    end)
    assert.Not.Nil(task.parent)
    assert.equal(current, task.parent)
  end)

  it("assigns no parent task", function()
    local task = tasks.run(function()
      return "test"
    end)
    assert.Nil(task.parent)
  end)

  it("starts a task when a created function is called from another coroutine", function()
    local result
    local created = nio.create(function(value)
      nio.sleep(1)
      result = value
    end, 1)
    local coroutine_task = coroutine.create(function()
      return created("completed")
    end)

    local ok, task = coroutine.resume(coroutine_task)
    assert.True(ok)
    assert.equals("dead", coroutine.status(coroutine_task))
    assert.Nil(task.parent)
    assert.True(vim.wait(1000, function()
      return result ~= nil
    end))
    assert.equals("completed", result)
  end)

  a.it("returns error in function", function()
    local success, err
    tasks.run(function()
      error("test")
    end, function(success_, err_)
      success, err = success_, err_
    end)
    nio.sleep(10)
    assert.False(success)
    assert.True(vim.endswith(vim.split(err, "\n")[2], "test"))
  end)

  a.it("returns error when wrapped function errors", function()
    local success, err
    local bad_wrapped = tasks.wrap(function()
      error("test")
    end, 1)
    tasks.run(bad_wrapped, function(success_, err_)
      success, err = success_, err_
    end)
    nio.sleep(10)
    assert.False(success)
    assert.True(vim.endswith(vim.split(err, "\n")[2], "test"))
  end)

  a.it("pcall returns result", function()
    local success, x, y = pcall(function()
      return 1, 2
    end)
    assert.True(success)
    assert.equals(1, x)
    assert.equals(2, y)
  end)

  a.it("pcall returns error", function()
    local success, err = pcall(function()
      error("test")
    end)
    assert.False(success)
    assert.True(vim.endswith(vim.split(err, "\n")[1], "test"))
  end)

  a.it("pcall returns error when wrapped function errors", function()
    local success, err = pcall(tasks.wrap(function(...)
      error("test")
    end, 1))

    nio.sleep(10)
    assert.False(success)
    assert.True(vim.endswith(vim.split(err, "\n")[1], "test"))
  end)

  a.it("current task", function()
    local current
    local task = tasks.run(function()
      current = tasks.current_task()
    end)
    assert.equal(task, current)
  end)
end)
