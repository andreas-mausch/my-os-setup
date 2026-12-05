#include <security/pam_appl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int converse(int count, const struct pam_message **messages,
                    struct pam_response **responses, void *data) {
    struct pam_response *reply = calloc(count, sizeof(*reply));
    if (!reply) return PAM_BUF_ERR;
    for (int i = 0; i < count; i++) {
        if (messages[i]->msg_style == PAM_PROMPT_ECHO_OFF)
            reply[i].resp = strdup(data);
        else if (messages[i]->msg_style == PAM_PROMPT_ECHO_ON)
            reply[i].resp = strdup("test");
    }
    *responses = reply;
    return PAM_SUCCESS;
}

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    char password[256];
    if (!fgets(password, sizeof(password), stdin)) return 2;
    password[strcspn(password, "\n")] = 0;
    struct pam_conv conversation = {converse, password};
    pam_handle_t *handle = NULL;
    int result = pam_start(argv[1], "test", &conversation, &handle);
    if (result == PAM_SUCCESS) result = pam_authenticate(handle, 0);
    if (result == PAM_SUCCESS) result = pam_acct_mgmt(handle, 0);
    if (result == PAM_SUCCESS) result = pam_setcred(handle, PAM_ESTABLISH_CRED);
    if (result == PAM_SUCCESS && strcmp(argv[2], "session") == 0)
        result = pam_open_session(handle, 0);
    if (result != PAM_SUCCESS)
        fprintf(stderr, "PAM test failed: %s\n", pam_strerror(handle, result));
    if (handle) pam_end(handle, result);
    memset(password, 0, sizeof(password));
    return result == PAM_SUCCESS ? 0 : 1;
}
