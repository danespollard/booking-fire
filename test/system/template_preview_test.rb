require "application_system_test_case"

class TemplatePreviewTest < ApplicationSystemTestCase
  setup do
    users(:one).availability_blocks.destroy_all
    visit new_session_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_on "Sign in"
    assert_selector ".calendar-day-cell"
  end

  test "preview uses sample dates as the body changes on an empty calendar" do
    visit new_template_path
    fill_in "template_body", with: "Open: {open_dates}"
    assert_selector "pre", text: "Open: Thu 2/19, Fri 2/20 (Evening), Thu 2/26"

    fill_in "template_body", with: "<b>{hold_dates}</b> {unknown}"
    assert_selector "pre", exact_text: "<b>Sat 2/21</b> {unknown}"
    fill_in "template_body", with: ""
    assert_no_selector "pre"
  end

  test "editing a template immediately previews its saved body" do
    template = users(:one).templates.create!(name: "Bookings", body: "Booked: {booked_dates}")
    visit edit_template_path(template)
    assert_selector "pre", text: "Booked: Sun 2/22 — Alice"
  end
end
