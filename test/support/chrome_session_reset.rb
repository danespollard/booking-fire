require "capybara/selenium/driver"

module ChromeSessionReset
  private

  def execute_cdp(command, params = {})
    return super unless command == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")

    storage_types = params[:storageTypes].split(",") - [ "cookies" ]
    origin = session&.server_url
    super(command, origin: origin, storageTypes: storage_types.join(",")) if origin && storage_types.any?
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeSessionReset)
