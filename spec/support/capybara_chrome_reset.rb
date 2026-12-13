# Hack: Capybara 3.40 resets Chrome with Storage.clearDataForOrigin(origin: "*"), which Chrome 159 rejects as an
# invalid URL. Clear the cookies through CDP instead. Remove once Capybara ships a fix.
module CapybaraChromeReset
  private
    def execute_cdp(cmd, params = {})
      super
    rescue Selenium::WebDriver::Error::InvalidArgumentError
      raise unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      super("Network.clearBrowserCookies")
    end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeReset)
